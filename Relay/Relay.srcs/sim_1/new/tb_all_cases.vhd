library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_all_cases is
end entity;

architecture sim of tb_all_cases is
    constant FOLDER : string  := "C:/Users/arnav/feeder-relay/tests/";
    constant CASES  : integer := 12;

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
    signal case_no        : integer := 0;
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
        file samples_file    : text;
        file events_file     : text;
        variable row         : line;
        variable adc         : integer;
        variable want_sample : integer;
        variable want_code   : integer;
        variable matched     : integer;
        variable total       : integer := 0;

        procedure wait_clocks(how_many : integer) is
        begin
            for i in 1 to how_many loop
                wait until falling_edge(clk);
            end loop;
        end procedure;
    begin
        for c in 1 to CASES loop

            -- Start each case with a clean relay and its own two files
            case_no <= c;
            matched := 0;
            file_open(samples_file, FOLDER & "case" & integer'image(c) & "_samples.txt", read_mode);
            file_open(events_file,  FOLDER & "case" & integer'image(c) & "_events.txt",  read_mode);
            rst <= '1';
            wait_clocks(2);
            rst <= '0';

            while not endfile(samples_file) loop
                readline(samples_file, row);
                read(row, adc);
                if breaker_closed = '0' then
                    adc := 2048;
                end if;

                sample       <= to_unsigned(adc, 12);
                sample_valid <= '1';
                wait_clocks(1);
                sample_valid <= '0';
                wait_clocks(11);

                while log_empty = '0' loop
                    assert not endfile(events_file)
                        report "WRONG: case " & integer'image(c) & ", extra event at sample " &
                               integer'image(to_integer(log_sample)) severity failure;
                    readline(events_file, row);
                    read(row, want_sample);
                    read(row, want_code);
                    assert to_integer(log_sample) = want_sample and log_code = want_code
                        report "WRONG: case " & integer'image(c) &
                               ", got " & integer'image(to_integer(log_sample)) &
                               " code " & integer'image(log_code) &
                               ", expected " & integer'image(want_sample) &
                               " code " & integer'image(want_code) severity failure;
                    matched := matched + 1;
                    log_read <= '1';
                    wait_clocks(1);
                    log_read <= '0';
                end loop;
            end loop;

            assert endfile(events_file)
                report "WRONG: case " & integer'image(c) & ", an event never happened"
                severity failure;
            file_close(samples_file);
            file_close(events_file);
            total := total + matched;
            report "Case " & integer'image(c) & " passed, events matched: " & integer'image(matched);
        end loop;

        report "All " & integer'image(CASES) & " cases passed, events matched: " & integer'image(total);
        done <= true;
        wait;
    end process;
end architecture;
