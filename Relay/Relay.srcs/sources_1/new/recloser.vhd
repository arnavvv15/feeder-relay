library ieee;
use ieee.std_logic_1164.all;

entity recloser is
    generic (
        WAIT_1  : natural := 1920;
        WAIT_2  : natural := 3840;
        WAIT_3  : natural := 7680;
        HEALTHY : natural := 19200
    );
    port (
        clk            : in  std_logic;
        rst            : in  std_logic;
        in_valid       : in  std_logic;
        trip           : in  std_logic;
        pickup         : in  std_logic;
        breaker_closed : out std_logic;
        clear          : out std_logic;
        event_valid    : out std_logic;
        event_code     : out integer range 0 to 7
    );
end entity;

architecture rtl of recloser is
    type state_t is (CLOSED, WAITING, RECLOSED, LOCKOUT);
    signal state     : state_t := CLOSED;
    signal tries     : integer range 0 to 3 := 0;
    signal timer     : integer range 0 to 32767 := 0;
    signal wait_time : integer range 0 to 32767;
    signal send_lock : std_logic := '0';
begin
    breaker_closed <= '1' when state = CLOSED or state = RECLOSED else '0';

    wait_time <= WAIT_1 when tries = 0 else
                 WAIT_2 when tries = 1 else
                 WAIT_3;

    process (clk)
    begin
        if rising_edge(clk) then
            clear       <= '0';
            event_valid <= '0';
            send_lock   <= '0';

            -- The lockout event goes out one clock after its trip
            if send_lock = '1' then
                event_valid <= '1';
                event_code  <= 3;
            end if;

            if in_valid = '1' then
                case state is

                    when CLOSED =>
                        if trip = '1' then
                            state       <= WAITING;
                            timer       <= 0;
                            event_valid <= '1';
                            event_code  <= 1;
                        end if;

                    when WAITING =>
                        if timer + 1 >= wait_time then
                            state       <= RECLOSED;
                            timer       <= 0;
                            tries       <= tries + 1;
                            clear       <= '1';
                            event_valid <= '1';
                            event_code  <= 2;
                        else
                            timer <= timer + 1;
                        end if;

                    when RECLOSED =>
                        if trip = '1' then
                            timer       <= 0;
                            event_valid <= '1';
                            event_code  <= 1;
                            if tries = 3 then
                                state     <= LOCKOUT;
                                send_lock <= '1';
                            else
                                state <= WAITING;
                            end if;
                        elsif pickup = '1' then
                            timer <= 0;
                        elsif timer + 1 >= HEALTHY then
                            state       <= CLOSED;
                            timer       <= 0;
                            tries       <= 0;
                            event_valid <= '1';
                            event_code  <= 4;
                        else
                            timer <= timer + 1;
                        end if;

                    when LOCKOUT =>
                        null;

                end case;
            end if;

            if rst = '1' then
                state       <= CLOSED;
                tries       <= 0;
                timer       <= 0;
                clear       <= '0';
                event_valid <= '0';
                send_lock   <= '0';
            end if;
        end if;
    end process;
end architecture;