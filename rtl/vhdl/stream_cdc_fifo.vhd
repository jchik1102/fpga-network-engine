-- VHDL-2008 version of the asynchronous FIFO, with Gray-code pointers after Cummings.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity stream_cdc_fifo is
  generic (
    WIDTH : positive := 37;
    ADDR  : positive := 4
  );
  port (
    s_clk, s_rst : in  std_logic;
    s_data       : in  std_logic_vector(WIDTH-1 downto 0);
    s_valid      : in  std_logic;
    s_ready      : out std_logic;
    m_clk, m_rst : in  std_logic;
    m_data       : out std_logic_vector(WIDTH-1 downto 0);
    m_valid      : out std_logic;
    m_ready      : in  std_logic
  );
end entity stream_cdc_fifo;

architecture rtl of stream_cdc_fifo is
  constant DEPTH : positive := 2**ADDR;
  subtype ptr_t is unsigned(ADDR downto 0);
  type mem_t is array (0 to DEPTH-1) of std_logic_vector(WIDTH-1 downto 0);

  signal mem : mem_t;
  signal w_bin, w_gray, r_bin, r_gray : ptr_t;
  signal w_sync1, w_sync2, r_sync1, r_sync2 : ptr_t;
  attribute ASYNC_REG : string;
  attribute ASYNC_REG of w_sync1, w_sync2, r_sync1, r_sync2 : signal is "TRUE";
  attribute altera_attribute : string;
  attribute altera_attribute of w_sync1, w_sync2, r_sync1, r_sync2 : signal is
    "-name SYNCHRONIZER_IDENTIFICATION FORCED_IF_ASYNCHRONOUS";

  signal w_bin_next, r_bin_next : ptr_t;
  signal full, empty, s_ready_i, m_valid_i, write_en : std_logic;

  function to_gray(b : ptr_t) return ptr_t is
  begin
    return b xor shift_right(b, 1);
  end function;
begin
  w_bin_next <= w_bin + 1;
  full <= '1' when w_gray = ((not r_sync2(ADDR downto ADDR-1)) & r_sync2(ADDR-2 downto 0)) else '0';
  s_ready_i <= not s_rst and not full;
  s_ready <= s_ready_i;
  write_en <= s_valid and s_ready_i;

  write_side : process (s_clk)
  begin
    if rising_edge(s_clk) then
      if s_rst = '1' then
        w_bin <= (others => '0'); w_gray <= (others => '0');
        r_sync1 <= (others => '0'); r_sync2 <= (others => '0');
      else
        r_sync1 <= r_gray; r_sync2 <= r_sync1;
        if write_en = '1' then
          w_bin <= w_bin_next;
          w_gray <= to_gray(w_bin_next);
        end if;
      end if;
    end if;
  end process;

  storage : process (s_clk)
  begin
    if rising_edge(s_clk) then
      if s_rst = '0' and write_en = '1' then
        mem(to_integer(w_bin(ADDR-1 downto 0))) <= s_data;
      end if;
    end if;
  end process;

  r_bin_next <= r_bin + 1;
  empty <= '1' when r_gray = w_sync2 else '0';
  m_valid_i <= not m_rst and not empty;
  m_valid <= m_valid_i;
  m_data <= mem(to_integer(r_bin(ADDR-1 downto 0)));

  read_side : process (m_clk)
  begin
    if rising_edge(m_clk) then
      if m_rst = '1' then
        r_bin <= (others => '0'); r_gray <= (others => '0');
        w_sync1 <= (others => '0'); w_sync2 <= (others => '0');
      else
        w_sync1 <= w_gray; w_sync2 <= w_sync1;
        if m_valid_i = '1' and m_ready = '1' then
          r_bin <= r_bin_next;
          r_gray <= to_gray(r_bin_next);
        end if;
      end if;
    end if;
  end process;
end architecture rtl;
