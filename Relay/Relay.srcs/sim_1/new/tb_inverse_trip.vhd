library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;
use std.textio.all;

entity tb_inverse_trip is
end entity;

architecture sim of tb_inverse_trip is
    signal clk       : std_logic := '0';
    signal rst       : std_logic := '1';
    signal clear     : std_logic := '0';
    signal x_valid   : std_logic := '0';
    signal x         : signed(12 downto 0) := (others => '0');
    signal s_valid   : std_logic;
    signal s         : unsigned(29 downto 0);
    signal out_valid : std_logic;
    signal pickup    : std_logic;
    signal trip      : std_logic;
    signal done      : boolean := false;
begin
    clk <= not clk after 5 ns when not done else '0';

    squares : entity work.sum_of_squares
        port map (clk => clk, rst => rst, x_valid => x_valid, x => x,
                  s_valid => s_valid, s => s);

    dut : entity work.inverse_trip
        port map (clk => clk, rst => rst, clear => clear,
                  s_valid => s_valid, s => s,
                  out_valid => out_valid, pickup => pickup, trip => trip);

    process
        file     f   : text open read_mode is "C:/Users/arnav/feeder-relay/samples.txt";
        variable row : line;
        variable adc : integer;
        variable k   : integer := 0;
        variable n   : integer;

        -- Sample number i of a 60 Hz sine wave, in counts
        function wave(amps : real; i : integer) return integer is
        begin
            return integer(round(400.0 * sqrt(2.0) * amps *
                                 sin(2.0 * MATH_PI * real(i) / 32.0)));
        end function;

        -- Send one sample, then wait five clocks for the decision
        procedure send(value : integer) is
        begin
            x       <= to_signed(value, 13);
            x_valid <= '1';
            wait until falling_edge(clk);
            x_valid <= '0';
            for i in 1 to 4 loop
                wait until falling_edge(clk);
            end loop;
            assert out_valid = '1'
                report "WRONG: no decision after five clocks" severity failure;
        end procedure;

        procedure send_wave(amps : real; how_many : integer) is
        begin
            for i in 0 to how_many - 1 loop
                send(wave(amps, i));
            end loop;
        end procedure;

        -- Send a fault until it trips, and check how many samples it took
        procedure time_fault(amps : real; expected : integer) is
        begin
            n := 0;
            while trip = '0' and n < 10000 loop
                send(wave(amps, n));
                n := n + 1;
            end loop;
            report "Fault tripped after " & integer'image(n) & " samples";
            assert n = expected
                report "WRONG: expected " & integer'image(expected) severity failure;
        end procedure;

        procedure pulse_clear is
        begin
            clear <= '1';
            wait until falling_edge(clk);
            clear <= '0';
            assert trip = '0'
                report "WRONG: clear did not empty the bucket" severity failure;
        end procedure;
    begin
        wait until falling_edge(clk);
        wait until falling_edge(clk);
        rst <= '0';

        -- Test 1: your samples must trip at the first line of events.txt
        while trip = '0' and not endfile(f) loop
            readline(f, row);
            read(row, adc);
            send(adc - 2048);
            k := k + 1;
        end loop;
        report "samples.txt tripped at sample " & integer'image(k - 1);
        assert k - 1 = 2213
            report "WRONG: expected sample 2213" severity failure;

        -- Test 2: smaller faults take longer
        pulse_clear;
        send_wave(0.26, 320);
        time_fault(0.8, 2900);
        pulse_clear;
        send_wave(0.26, 320);
        time_fault(0.625, 6017);

        -- Test 3: a break in the fault empties the bucket
        pulse_clear;
        send_wave(0.26, 320);
        send_wave(0.8, 2880);
        assert trip = '0' and pickup = '1'
            report "WRONG: should be timing but not tripped" severity failure;
        send_wave(0.26, 320);
        assert pickup = '0'
            report "WRONG: pickup stayed on" severity failure;
        time_fault(0.8, 2900);

        -- Test 4: S exactly at pickup must not start the timer
        pulse_clear;
        for i in 1 to 100 loop
            send(200);
        end loop;
        assert pickup = '0'
            report "WRONG: started exactly at pickup" severity failure;
        send(201);
        assert pickup = '1'
            report "WRONG: did not start just above pickup" severity failure;

        report "inverse_trip test finished";
        done <= true;
        wait;
    end process;
end architecture;