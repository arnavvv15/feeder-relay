library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_feeder_relay is
end entity;

architecture sim of tb_feeder_relay is
    signal clk            : std_logic := '0';
    signal rst            : std_logic := '1';
    signal sample_valid   : std_logic := '0';
    signal sample         : unsigned(11 downto 0) := to_unsigned(2048, 12);
    signal breaker_closed : std_logic;
    signal log_read       : std_logic := '0';
    signal log_code       : integer range 0 to 7;
    signal log_sample     : unsigned(31 downto 0);
    signal log_empty      : std_logic;
    signal log_full       : std_logic;
    signal log_overflow   : std_logic;
    signal done           : boolean := false;
begin
    clk <= not clk after 5 ns when not done else '0';

    dut : entity work.feeder_relay
        port map (clk => clk, rst => rst,
                  sample_valid => sample_valid, sample => sample,
                  breaker_closed => breaker_closed,
                  log_read => log_read, log_code => log_code,
                  log_sample => log_sample, log_empty => log_empty,
                  log_full => log_full, log_overflow => log_overflow);

    process
        file samples_file : text open read_mode is "C:/Users/arnav/feeder-relay/samples.txt";
        file events_file  : text open read_mode is "C:/Users/arnav/feeder-relay/events.txt";
        variable row         : line;
        variable adc         : integer;
        variable want_sample : integer;
        variable want_code   : integer;
        variable matched     : integer := 0;

        procedure wait_clocks(how_many : integer) is
        begin
            for i in 1 to how_many loop
                wait until falling_edge(clk);
            end loop;
        end procedure;
    begin
        wait_clocks(2);
        rst <= '0';

        while not endfile(samples_file) loop
            readline(samples_file, row);
            read(row, adc);

            -- An open breaker means zero current, and zero current reads 2048
            if breaker_closed = '0' then
                adc := 2048;
            end if;

            -- Send one sample, then give the relay time to decide
            sample       <= to_unsigned(adc, 12);
            sample_valid <= '1';
            wait_clocks(1);
            sample_valid <= '0';
            wait_clocks(15);

            -- Compare every new event with the next line of events.txt
            while log_empty = '0' loop
                assert not endfile(events_file)
                    report "WRONG: extra event at sample " &
                           integer'image(to_integer(log_sample)) severity failure;
                readline(events_file, row);
                read(row, want_sample);
                read(row, want_code);
                assert to_integer(log_sample) = want_sample and log_code = want_code
                    report "WRONG: got " & integer'image(to_integer(log_sample)) &
                           " code " & integer'image(log_code) &
                           ", expected " & integer'image(want_sample) &
                           " code " & integer'image(want_code) severity failure;
                matched := matched + 1;
                report "Event " & integer'image(matched) &
                       " matches: sample " & integer'image(want_sample) &
                       ", code " & integer'image(want_code);
                log_read <= '1';
                wait_clocks(1);
                log_read <= '0';
            end loop;

            wait_clocks(4);
        end loop;

        assert endfile(events_file)
            report "WRONG: some events never happened" severity failure;
        report "feeder_relay test finished, events matched: " & integer'image(matched);
        done <= true;
        wait;
    end process;
end architecture;