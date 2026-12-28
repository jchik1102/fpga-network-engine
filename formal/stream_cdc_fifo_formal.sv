// Formal properties of the asynchronous FIFO with two independent clocks.
`ifdef FORMAL
module stream_cdc_fifo_formal #(parameter int WIDTH = 4, ADDR = 2) (
  input logic s_clk, m_clk, s_rst, m_rst,
  input logic [WIDTH-1:0] s_data,
  input logic s_valid, m_ready,
  input logic track_this
);
  localparam int DEPTH = 1 << ADDR;
  localparam logic [ADDR:0] MASK = '1;
  logic s_ready, m_valid;
  logic [WIDTH-1:0] m_data;

  stream_cdc_fifo #(.WIDTH(WIDTH), .ADDR(ADDR)) dut(.*);

  function automatic logic [ADDR:0] to_bin(input logic [ADDR:0] g);
    logic [ADDR:0] b;
    b[ADDR] = g[ADDR];
    for (int i = ADDR - 1; i >= 0; i--) b[i] = b[i+1] ^ g[i];
    return b;
  endfunction

  logic s_reset_done = 1'b0, m_reset_done = 1'b0;
  always_ff @(posedge s_clk) if (s_rst) s_reset_done <= 1'b1;
  always_ff @(posedge m_clk) if (m_rst) m_reset_done <= 1'b1;
  wire both_done = s_reset_done && m_reset_done;
  always_comb begin
    if (!s_reset_done) assume (s_rst);
    if (!m_reset_done) assume (m_rst);
    if (s_reset_done) assume (!s_rst);
    if (m_reset_done) assume (!m_rst);
  end
  always_ff @(posedge s_clk) if (!m_reset_done) assume (s_rst);
  always_ff @(posedge m_clk) if (!s_reset_done) assume (m_rst);

  wire [ADDR:0] count = dut.w_bin - dut.r_bin;
  wire [ADDR:0] r_seen_by_w = to_bin(dut.r_sync2);
  wire [ADDR:0] w_seen_by_r = to_bin(dut.w_sync2);

  always_comb if (both_done) begin
    ap_no_overflow: assert (count <= DEPTH);
    if (m_valid) ap_no_underflow: assert (count != 0);
    ap_w_gray: assert (dut.w_gray == (dut.w_bin ^ (dut.w_bin >> 1)));
    ap_r_gray: assert (dut.r_gray == (dut.r_bin ^ (dut.r_bin >> 1)));
    ap_r_view_lags: assert (((dut.r_bin - r_seen_by_w) & MASK) <= ((dut.w_bin - r_seen_by_w) & MASK)
                            && ((dut.w_bin - r_seen_by_w) & MASK) <= DEPTH);
    ap_w_view_lags: assert (((w_seen_by_r - dut.r_bin) & MASK) <= count);
    ap_r_stages: assert (((dut.r_bin - to_bin(dut.r_sync1)) & MASK) <= ((dut.r_bin - r_seen_by_w) & MASK));
    ap_w_stages: assert (((dut.w_bin - to_bin(dut.w_sync1)) & MASK) <= ((dut.w_bin - w_seen_by_r) & MASK));
  end

  logic armed = 1'b0, seen = 1'b0;
  logic [ADDR:0] track_pos;
  logic [WIDTH-1:0] track_data;
  wire tracking = armed && !seen;
  always_ff @(posedge s_clk)
    if (!s_rst && s_valid && s_ready && track_this && !armed) begin
      armed <= 1'b1; track_pos <= dut.w_bin; track_data <= s_data;
    end
  always_ff @(posedge m_clk)
    if (!m_rst && tracking && m_valid && m_ready && dut.r_bin == track_pos) seen <= 1'b1;
  always_comb if (both_done && tracking) begin
    ap_track_inside: assert (((track_pos - dut.r_bin) & MASK) < count);
    ap_track_held: assert (dut.mem[track_pos[ADDR-1:0]] == track_data);
    if (m_valid && dut.r_bin == track_pos) ap_data: assert (m_data == track_data);
  end

  always_comb if (both_done) begin
    cp_full: cover (!s_ready);
    cp_tracked_word_drained: cover (seen && count == 0);
    cp_tracked_word_read: cover (seen);
  end
endmodule
`endif
