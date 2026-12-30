library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;

entity tb_instant_trip is
end entity;

architecture sim of tb_instant_trip is
    signal clk     : std_logic := '0';
    signal rst     : std_logic := '1';
    signal clear   : std_logic := '0';
    signal x_valid : std_logic := '0';
    signal x       : signed(12 downto 0) := (others => '0');
    signal s_valid : std_logic;
    signal s       : unsigned(29 downto 0);
    signal trip    : std_logic;
    signal done    : boolean := false;
begin
    clk <= not clk after 5 ns when not done else '0';

    squares : entity work.sum_of_squares
        port map (clk => clk, rst => rst, x_valid => x_valid, x => x,
                  s_valid => s_valid, s => s);

    dut : entity work.instant_trip
        port map (clk => clk, rst => rst, clear => clear,
                  s_valid => s_valid, s => s, trip => trip);

    process
        variable n : integer;

        -- Sample number k of a 60 Hz sine wave, in counts
        function wave(amps : real; k : integer) return integer is
        begin
            return integer(round(400.0 * sqrt(2.0) * amps *
                                 sin(2.0 * MATH_PI * real(k) / 32.0)));
        end function;

        -- Send one sample, then wait until trip has updated
        procedure send(value : integer) is
        begin
            x       <= to_signed(value, 13);
            x_valid <= '1';
            wait until falling_edge(clk);
            x_valid <= '0';
            for i in 1 to 3 loop
                wait until falling_edge(clk);
            end loop;
        end procedure;

        -- Send the same value several times in a row
        procedure send_many(value : integer; how_many : integer) is
        begin
            for k in 1 to how_many loop
                send(value);
            end loop;
        end procedure;

        procedure expect(value : std_logic; test : string) is
        begin
            assert trip = value
                report "WRONG: " & test severity failure;
        end procedure;
    begin
        wait until falling_edge(clk);
        wait until falling_edge(clk);
        rst <= '0';

        -- Test 1: normal load, then a 2.0 A fault
        for k in 0 to 319 loop
            send(wave(0.26, k));
            expect('0', "normal load tripped");
        end loop;
        n := 0;
        while trip = '0' and n < 200 loop
            send(wave(2.0, n));
            n := n + 1;
        end loop;
        report "2.0 A fault tripped on sample " & integer'image(n);
        assert n = 63
            report "WRONG: expected a trip on sample 63" severity failure;

        -- Test 2: clear switches the trip off
        clear <= '1';
        wait until falling_edge(clk);
        clear <= '0';
        expect('0', "clear did not work");
        send_many(0, 32);

        -- Test 3: a 1.46 A fault is too small
        for k in 0 to 319 loop
            send(wave(1.46, k));
            expect('0', "1.46 A tripped");
        end loop;
        send_many(0, 32);

        -- Test 4: S exactly at the limit must not count
        for k in 1 to 100 loop
            send(680);
            expect('0', "tripped exactly at the limit");
        end loop;

        -- Test 5: 39 samples above the limit is not enough
        send_many(681, 39);
        expect('0', "tripped after 39 samples");
        send_many(0, 32);
        expect('0', "tripped after S dropped");

        -- Test 6: 40 in a row is enough
        send_many(680, 32);
        send_many(681, 39);
        expect('0', "tripped one sample early");
        send(681);
        expect('1', "did not trip at 40 samples");

        report "instant_trip test finished";
        done <= true;
        wait;
    end process;
end architecture;