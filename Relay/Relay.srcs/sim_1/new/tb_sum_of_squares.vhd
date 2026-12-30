library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_sum_of_squares is
end entity;

architecture sim of tb_sum_of_squares is
  signal clk       : std_logic := '0';
  signal rst       : std_logic := '1';
  signal x_valid   : std_logic := '0';
  signal x         : signed(12 downto 0) := (others => '0');
  signal s_valid   : std_logic;
  signal s         : unsigned(29 downto 0);
  signal sample_no : integer := 0;
  signal done      : boolean := false;
begin
  clk <= not clk after 5 ns when not done else '0';

  dut : entity work.sum_of_squares
    port map (
      clk => clk, rst => rst,
      x_valid => x_valid, x => x,
      s_valid => s_valid, s => s
    );

  process
    file f : text open read_mode is "C:/Users/arnav/feeder-relay/samples.txt";
    variable row : line;
    variable adc : integer;
    type history_t is array (0 to 31) of integer;
    variable history  : history_t := (others => 0);
    variable expected : integer;
    variable k        : integer := 0;
    variable seen     : boolean := false;
  begin
    wait until falling_edge(clk);
    wait until falling_edge(clk);
    rst <= '0';

    while not endfile(f) loop
      readline(f, row);
      read(row, adc);

      -- Work out the answer the slow way, like relay.py
      history(k mod 32) := adc - 2048;
      expected := 0;
      for i in 0 to 31 loop
        expected := expected + history(i) * history(i);
      end loop;

      -- Send one sample, then wait two clocks for S
      sample_no <= k;
      x <= to_signed(adc - 2048, 13);
      x_valid <= '1';
      wait until falling_edge(clk);
      x_valid <= '0';
      wait until falling_edge(clk);

      assert s_valid = '1'
        report "WRONG: s_valid is not high at sample " & integer'image(k)
        severity failure;
      assert to_integer(s) = expected
        report "WRONG: at sample " & integer'image(k) &
               " S is " & integer'image(to_integer(s)) &
               " but should be " & integer'image(expected)
        severity failure;

      if to_integer(s) > 1280000 and not seen then
        report "S first above pickup at sample " & integer'image(k);
        seen := true;
      end if;

      wait until falling_edge(clk);
      k := k + 1;
    end loop;

    report "sum_of_squares test finished, samples checked: " & integer'image(k);
    done <= true;
    wait;
  end process;
end architecture;