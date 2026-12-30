library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_event_fifo is
end entity;

architecture sim of tb_event_fifo is
    signal clk       : std_logic := '0';
    signal rst       : std_logic := '1';
    signal wr_en     : std_logic := '0';
    signal wr_code   : integer range 0 to 7 := 0;
    signal wr_sample : unsigned(31 downto 0) := (others => '0');
    signal rd_en     : std_logic := '0';
    signal rd_code   : integer range 0 to 7;
    signal rd_sample : unsigned(31 downto 0);
    signal empty     : std_logic;
    signal full      : std_logic;
    signal overflow  : std_logic;
    signal done      : boolean := false;
begin
    clk <= not clk after 5 ns when not done else '0';

    dut : entity work.event_fifo
        port map (clk => clk, rst => rst,
                  wr_en => wr_en, wr_code => wr_code, wr_sample => wr_sample,
                  rd_en => rd_en, rd_code => rd_code, rd_sample => rd_sample,
                  empty => empty, full => full, overflow => overflow);

    process

        procedure put(sample : integer; code : integer) is
        begin
            wr_sample <= to_unsigned(sample, 32);
            wr_code   <= code;
            wr_en     <= '1';
            wait until falling_edge(clk);
            wr_en     <= '0';
        end procedure;

        -- Check the event waiting at the output
        procedure expect_front(sample : integer; code : integer) is
        begin
            assert empty = '0'
                report "WRONG: empty too early" severity failure;
            assert to_integer(rd_sample) = sample and rd_code = code
                report "WRONG: got " & integer'image(to_integer(rd_sample)) &
                       " code " & integer'image(rd_code) &
                       ", expected " & integer'image(sample) &
                       " code " & integer'image(code) severity failure;
        end procedure;

        -- Check it, then take it out
        procedure take(sample : integer; code : integer) is
        begin
            expect_front(sample, code);
            rd_en <= '1';
            wait until falling_edge(clk);
            rd_en <= '0';
        end procedure;

        procedure expect_flags(e : std_logic; f : std_logic; o : std_logic) is
        begin
            assert empty = e and full = f and overflow = o
                report "WRONG: flags" severity failure;
        end procedure;
    begin
        wait until falling_edge(clk);
        rst <= '0';
        expect_flags('1', '0', '0');

        -- Test 1: your answer key goes in, and comes out in the same order
        put(2213, 1);
        put(4133, 2);
        put(5384, 1);
        put(9224, 2);
        put(10478, 1);
        put(18158, 2);
        put(19413, 1);
        put(19413, 3);
        expect_flags('0', '0', '0');
        take(2213, 1);
        take(4133, 2);
        take(5384, 1);
        take(9224, 2);
        take(10478, 1);
        take(18158, 2);
        take(19413, 1);
        take(19413, 3);
        expect_flags('1', '0', '0');
        report "Test 1 passed: first in, first out";

        -- Test 2: reading when empty does nothing
        rd_en <= '1';
        wait until falling_edge(clk);
        rd_en <= '0';
        expect_flags('1', '0', '0');
        report "Test 2 passed: reading when empty is safe";

        -- Test 3: send 20 events into 16 slots
        for i in 1 to 16 loop
            put(100 + i, 1);
        end loop;
        expect_flags('0', '1', '0');
        for i in 17 to 20 loop
            put(100 + i, 2);
        end loop;
        expect_flags('0', '1', '1');
        for i in 1 to 16 loop
            take(100 + i, 1);
        end loop;
        expect_flags('1', '0', '1');
        report "Test 3 passed: old events kept, overflow flagged";

        -- Test 4: reset clears the overflow flag
        rst <= '1';
        wait until falling_edge(clk);
        rst <= '0';
        expect_flags('1', '0', '0');
        report "Test 4 passed: reset";

        -- Test 5: read and write on the same clock, 40 times
        put(500, 1);
        for i in 501 to 540 loop
            expect_front(i - 1, 1);
            rd_en <= '1';
            put(i, 1);
            rd_en <= '0';
            expect_flags('0', '0', '0');
        end loop;
        take(540, 1);
        expect_flags('1', '0', '0');
        report "Test 5 passed: read and write together";

        report "event_fifo test finished";
        done <= true;
        wait;
    end process;
end architecture;