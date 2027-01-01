// =============================================================================
// tt_um_chimera_gpu.sv — Tiny Tapeout (SkyWater 130 nm) Wrapper
// Exposes a compact Chimera edge-function GPU triangle rasterizer over the
// standard Tiny Tapeout 1x1 tile pinout (8 in, 8 out, 8 bidir).
//
// Command protocol (load vertices via ui_in[7:0] while uio_in[0] = 1):
//   uio_in[3:1] selects register (0..5): v0_x, v0_y, v1_x, v1_y, v2_x, v2_y
//   uio_in[4]   = start pulse (1 cycle, starts 16x16 raster scan)
//
// Output mapping:
//   uo_out[7:4] = cur_x[3:0]
//   uo_out[3:0] = cur_y[3:0]
//   uio_out[5]  = px_inside (1 if current pixel lies inside triangle)
//   uio_out[6]  = px_valid
//   uio_out[7]  = done
// =============================================================================
`default_nettype none

module tt_um_chimera_gpu (
    input  wire [7:0] ui_in,    // Vertex coordinate byte
    output wire [7:0] uo_out,   // {px_x[3:0], px_y[3:0]}
    input  wire [7:0] uio_in,   // [0]=load_en, [3:1]=reg_sel, [4]=start
    output wire [7:0] uio_out,  // [5]=inside, [6]=valid, [7]=done
    output wire [7:0] uio_oe,   // 1=output on [7:5], 0=input on [4:0]
    input  wire       ena,      // Always 1 when powered on
    input  wire       clk,
    input  wire       rst_n
);

    // Default triangle vertices (overwritable via ui_in + uio_in)
    reg signed [7:0] v0_x, v0_y, v1_x, v1_y, v2_x, v2_y;
    reg              running;
    reg [3:0]        cur_x, cur_y;
    reg              px_valid, px_inside, done;

    wire load_en  = uio_in[0] && ena;
    wire [2:0] reg_sel = uio_in[3:1];
    wire start_cmd = uio_in[4] && ena;

    // Signed edge function (16-bit safe for 0..15 screen coords)
    function signed [15:0] edge_fn(
        input signed [7:0] ax, ay,
        input signed [7:0] bx, by,
        input signed [7:0] px, py
    );
        reg signed [15:0] dxp, dyp, dxe, dye;
        begin
            dxp = $signed({{8{px[7]}}, px}) - $signed({{8{ax[7]}}, ax});
            dyp = $signed({{8{py[7]}}, py}) - $signed({{8{ay[7]}}, ay});
            dxe = $signed({{8{bx[7]}}, bx}) - $signed({{8{ax[7]}}, ax});
            dye = $signed({{8{by[7]}}, by}) - $signed({{8{ay[7]}}, ay});
            edge_fn = (dxp * dye) - (dyp * dxe);
        end
    endfunction

    wire signed [7:0] sx = {4'd0, cur_x};
    wire signed [7:0] sy = {4'd0, cur_y};
    wire signed [15:0] e0 = edge_fn(v0_x, v0_y, v1_x, v1_y, sx, sy);
    wire signed [15:0] e1 = edge_fn(v1_x, v1_y, v2_x, v2_y, sx, sy);
    wire signed [15:0] e2 = edge_fn(v2_x, v2_y, v0_x, v0_y, sx, sy);
    wire hit = ((e0 >= 0) && (e1 >= 0) && (e2 >= 0)) ||
               ((e0 <= 0) && (e1 <= 0) && (e2 <= 0));

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            v0_x      <= 8'sd8;  v0_y <= 8'sd1;
            v1_x      <= 8'sd2;  v1_y <= 8'sd14;
            v2_x      <= 8'sd14; v2_y <= 8'sd12;
            running   <= 1'b0;
            cur_x     <= 4'd0;
            cur_y     <= 4'd0;
            px_valid  <= 1'b0;
            px_inside <= 1'b0;
            done      <= 1'b0;
        end else if (ena) begin
            done <= 1'b0;
            if (load_en) begin
                case (reg_sel)
                    3'd0: v0_x <= $signed(ui_in);
                    3'd1: v0_y <= $signed(ui_in);
                    3'd2: v1_x <= $signed(ui_in);
                    3'd3: v1_y <= $signed(ui_in);
                    3'd4: v2_x <= $signed(ui_in);
                    3'd5: v2_y <= $signed(ui_in);
                    default: ;
                endcase
            end

            if (start_cmd && !running) begin
                running  <= 1'b1;
                cur_x    <= 4'd0;
                cur_y    <= 4'd0;
                px_valid <= 1'b0;
            end else if (running) begin
                px_valid  <= 1'b1;
                px_inside <= hit;
                if (cur_x == 4'd15) begin
                    cur_x <= 4'd0;
                    if (cur_y == 4'd15) begin
                        running <= 1'b0;
                        done    <= 1'b1;
                    end else begin
                        cur_y <= cur_y + 4'd1;
                    end
                end else begin
                    cur_x <= cur_x + 4'd1;
                end
            end else begin
                px_valid <= 1'b0;
            end
        end
    end

    assign uo_out  = {cur_x, cur_y};
    assign uio_out = {done, px_valid, px_inside, 5'b00000};
    assign uio_oe  = 8'b1110_0000;

endmodule
`default_nettype wire
