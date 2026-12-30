library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_offset_removal is
end entity;

architecture sim of tb_offset_removal is
    signal clk          : std_logic := '0';
    signal rst          : std_logic := '1';
    signal sample_valid : std_logic := '0';
    signal sample       : unsigned(11 downto 0) := (others => '0');
    signal x_valid      : std_logic;
    signal x            : signed(12 downto 0);
begin
    clk <= not clk after 5 ns;

    dut : entity work.offset_removal
        port map (
            clk          => clk,
            rst          => rst,
            sample_valid => sample_valid,
            sample       => sample,
            x_valid      => x_valid,
            x            => x
        );

    process
        procedure check(value : integer; expected : integer) is
        begin
            sample       <= to_unsigned(value, 12);
            sample_valid <= '1';
            wait until falling_edge(clk);
            sample_valid <= '0';
            assert x_valid = '1'
                report "x_valid did not go high" severity error;
            assert to_integer(x) = expected
                report "WRONG: sample " & integer'image(value) &
                       " gave " & integer'image(to_integer(x)) severity error;
            wait until falling_edge(clk);
            assert x_valid = '0'
                report "x_valid stayed high" severity error;
            wait until falling_edge(clk);
        end procedure;
    begin
        wait until falling_edge(clk);
        wait until falling_edge(clk);
        rst <= '0';

        check(2048, 0);
        check(2077, 29);
        check(1222, -826);
        check(0, -2048);
        check(4095, 2047);

        report "offset_removal test finished";
        wait;
    end process;
end architecture;