library ieee;
use ieee.std_logic_1164.all;

entity tb_recloser is
end entity;

architecture sim of tb_recloser is
    signal clk            : std_logic := '0';
    signal rst            : std_logic := '1';
    signal in_valid       : std_logic := '0';
    signal trip           : std_logic := '0';
    signal pickup         : std_logic := '0';
    signal breaker_closed : std_logic;
    signal clear          : std_logic;
    signal event_valid    : std_logic;
    signal event_code     : integer range 0 to 7;
    signal done           : boolean := false;
begin
    clk <= not clk after 5 ns when not done else '0';

    -- Short waits, so the whole story fits in one picture
    dut : entity work.recloser
        generic map (WAIT_1 => 10, WAIT_2 => 20, WAIT_3 => 40, HEALTHY => 30)
        port map (clk => clk, rst => rst, in_valid => in_valid,
                  trip => trip, pickup => pickup,
                  breaker_closed => breaker_closed, clear => clear,
                  event_valid => event_valid, event_code => event_code);

    process

        -- After one clock, check the event. A code of 0 means no event.
        procedure check_event(code : integer) is
        begin
            if code = 0 then
                assert event_valid = '0'
                    report "WRONG: unexpected event " & integer'image(event_code)
                    severity failure;
            else
                assert event_valid = '1' and event_code = code
                    report "WRONG: expected event " & integer'image(code)
                    severity failure;
            end if;
        end procedure;

        -- Send one sample, and say which events should come out
        procedure send(t : std_logic; p : std_logic;
                       code : integer; second_code : integer := 0) is
        begin
            trip     <= t;
            pickup   <= p;
            in_valid <= '1';
            wait until falling_edge(clk);
            in_valid <= '0';
            check_event(code);
            assert (clear = '1') = (code = 2)
                report "WRONG: clear" severity failure;
            wait until falling_edge(clk);
            check_event(second_code);
            wait until falling_edge(clk);
            check_event(0);
        end procedure;

        procedure send_quiet(how_many : integer) is
        begin
            for i in 1 to how_many loop
                send('0', '0', 0);
            end loop;
        end procedure;

        procedure send_fault(how_many : integer) is
        begin
            for i in 1 to how_many loop
                send('0', '1', 0);
            end loop;
        end procedure;

        procedure expect_breaker(value : std_logic) is
        begin
            assert breaker_closed = value
                report "WRONG: breaker state" severity failure;
        end procedure;

        -- After a trip: open for exactly wait_time samples, then close
        procedure check_wait(wait_time : integer) is
        begin
            expect_breaker('0');
            send_quiet(wait_time - 1);
            expect_breaker('0');
            send('0', '0', 2);
            expect_breaker('1');
        end procedure;

        procedure reset is
        begin
            rst <= '1';
            wait until falling_edge(clk);
            rst <= '0';
            expect_breaker('1');
        end procedure;
    begin
        wait until falling_edge(clk);
        reset;

        -- Test 1: a permanent fault trips four times, then locks out
        send_quiet(5);
        send_fault(5);
        send('1', '1', 1);
        check_wait(10);
        send_fault(5);
        send('1', '1', 1);
        check_wait(20);
        send_fault(5);
        send('1', '1', 1);
        check_wait(40);
        send_fault(5);
        send('1', '1', 1, 3);
        expect_breaker('0');
        send_quiet(60);
        expect_breaker('0');
        report "Test 1 passed: permanent fault, lockout";

        -- Test 2: the fault clears, so the breaker stays closed
        reset;
        send_quiet(5);
        send('1', '1', 1);
        check_wait(10);
        send_quiet(29);
        send('0', '0', 4);
        expect_breaker('1');
        report "Test 2 passed: fault cleared, healthy event";

        -- Test 3: tries went back to 0, so the next wait is short again
        send('1', '1', 1);
        check_wait(10);
        report "Test 3 passed: tries were reset";

        -- Test 4: one sample above pickup restarts the healthy count
        send_quiet(29);
        send_fault(1);
        send_quiet(29);
        send('0', '0', 4);
        report "Test 4 passed: healthy means in a row";

        report "recloser test finished";
        done <= true;
        wait;
    end process;
end architecture;