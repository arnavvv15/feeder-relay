library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sum_of_squares is
  port (
    clk     : in  std_logic;
    rst     : in  std_logic;
    x_valid : in  std_logic;
    x       : in  signed(12 downto 0);
    s_valid : out std_logic;
    s       : out unsigned(29 downto 0)
  );
end entity;

architecture rtl of sum_of_squares is
  type window_t is array (0 to 31) of unsigned(25 downto 0);
  signal window   : window_t := (others => (others => '0'));
  signal ptr      : unsigned(4 downto 0) := (others => '0');
  signal sq       : unsigned(25 downto 0) := (others => '0');
  signal sq_valid : std_logic := '0';
  signal total    : unsigned(29 downto 0) := (others => '0');
begin
  s <= total;

  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        window   <= (others => (others => '0'));
        ptr      <= (others => '0');
        sq       <= (others => '0');
        sq_valid <= '0';
        total    <= (others => '0');
        s_valid  <= '0';
      else
        -- Clock 1: square the new sample
        sq_valid <= x_valid;
        if x_valid = '1' then
          sq <= unsigned(x * x);
        end if;

        -- Clock 2: add the newest square, remove the oldest
        s_valid <= sq_valid;
        if sq_valid = '1' then
          total <= total + sq - window(to_integer(ptr));
          window(to_integer(ptr)) <= sq;
          ptr <= ptr + 1;
        end if;
      end if;
    end if;
  end process;
end architecture;