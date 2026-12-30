library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.relay_tables.all;

entity inverse_trip is
    generic (
        LIMIT : natural := 1280000
    );
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        clear     : in  std_logic;
        s_valid   : in  std_logic;
        s         : in  unsigned(29 downto 0);
        out_valid : out std_logic;
        pickup    : out std_logic;
        trip      : out std_logic
    );
end entity;

architecture rtl of inverse_trip is
    constant FULL : natural := 2**24;

    signal product : unsigned(43 downto 0) := (others => '0');
    signal a       : unsigned(17 downto 0);
    signal step    : natural range 0 to 32767 := 0;
    signal bucket  : unsigned(24 downto 0) := (others => '0');
    signal above1, above2, above3 : std_logic := '0';
    signal valid1, valid2, valid3 : std_logic := '0';
begin
    a         <= product(43 downto 26);
    trip      <= '1' when bucket >= FULL else '0';
    pickup    <= above3;
    out_valid <= valid3;

    process (clk)
    begin
        if rising_edge(clk) then
            valid1 <= s_valid;
            valid2 <= valid1;
            valid3 <= valid2;

            -- Clock 1: compare with pickup, and multiply
            if s_valid = '1' then
                if s > LIMIT then
                    above1 <= '1';
                else
                    above1 <= '0';
                end if;
                product <= s * to_unsigned(13422, 14);
            end if;

            -- Clock 2: look up how much to pour in
            if valid1 = '1' then
                above2 <= above1;
                if a < 512 then
                    step <= FINE(to_integer(a(7 downto 0)));
                elsif a < 4096 then
                    step <= COARSE(to_integer(a(11 downto 4)));
                else
                    step <= COARSE(255);
                end if;
            end if;

            -- Clock 3: fill the bucket, or empty it
            if valid2 = '1' then
                above3 <= above2;
                if above2 = '0' then
                    bucket <= (others => '0');
                elsif bucket < FULL then
                    bucket <= bucket + step;
                end if;
            end if;

            if clear = '1' then
                bucket <= (others => '0');
            end if;

            if rst = '1' then
                valid1 <= '0';
                valid2 <= '0';
                valid3 <= '0';
                above3 <= '0';
                bucket <= (others => '0');
            end if;
        end if;
    end process;
end architecture;