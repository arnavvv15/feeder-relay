library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity feeder_relay is
    generic (
        PICKUP_LIMIT  : natural := 1280000;
        INSTANT_LIMIT : natural := 14796800;
        WAIT_1        : natural := 1920;
        WAIT_2        : natural := 3840;
        WAIT_3        : natural := 7680;
        HEALTHY       : natural := 19200
    );
    port (
        clk            : in  std_logic;
        rst            : in  std_logic;
        sample_valid   : in  std_logic;
        sample         : in  unsigned(11 downto 0);
        breaker_closed : out std_logic;
        log_read       : in  std_logic;
        log_code       : out integer range 0 to 7;
        log_sample     : out unsigned(31 downto 0);
        log_empty      : out std_logic;
        log_full       : out std_logic;
        log_overflow   : out std_logic
    );
end entity;

architecture rtl of feeder_relay is
    signal x_valid, s_valid, decision     : std_logic;
    signal x                              : signed(12 downto 0);
    signal s                              : unsigned(29 downto 0);
    signal fast_trip, slow_trip, any_trip : std_logic;
    signal pickup, clear                  : std_logic;
    signal event_valid                    : std_logic;
    signal event_code                     : integer range 0 to 7;
    signal sample_no                      : unsigned(31 downto 0) := (others => '1');
begin

    offset : entity work.offset_removal
        port map (clk => clk, rst => rst,
                  sample_valid => sample_valid, sample => sample,
                  x_valid => x_valid, x => x);

    squares : entity work.sum_of_squares
        port map (clk => clk, rst => rst, x_valid => x_valid, x => x,
                  s_valid => s_valid, s => s);

    fast : entity work.instant_trip
        generic map (LIMIT => INSTANT_LIMIT)
        port map (clk => clk, rst => rst, clear => clear,
                  s_valid => s_valid, s => s, trip => fast_trip);

    slow : entity work.inverse_trip
        generic map (LIMIT => PICKUP_LIMIT)
        port map (clk => clk, rst => rst, clear => clear,
                  s_valid => s_valid, s => s,
                  out_valid => decision, pickup => pickup, trip => slow_trip);

    any_trip <= fast_trip or slow_trip;

    brain : entity work.recloser
        generic map (WAIT_1 => WAIT_1, WAIT_2 => WAIT_2,
                     WAIT_3 => WAIT_3, HEALTHY => HEALTHY)
        port map (clk => clk, rst => rst, in_valid => decision,
                  trip => any_trip, pickup => pickup,
                  breaker_closed => breaker_closed, clear => clear,
                  event_valid => event_valid, event_code => event_code);

    -- Number the samples. It starts at all ones, so the first one is 0.
    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                sample_no <= (others => '1');
            elsif sample_valid = '1' then
                sample_no <= sample_no + 1;
            end if;
        end if;
    end process;

    logbook : entity work.event_fifo
        port map (clk => clk, rst => rst,
                  wr_en => event_valid, wr_code => event_code, wr_sample => sample_no,
                  rd_en => log_read, rd_code => log_code, rd_sample => log_sample,
                  empty => log_empty, full => log_full, overflow => log_overflow);

end architecture;