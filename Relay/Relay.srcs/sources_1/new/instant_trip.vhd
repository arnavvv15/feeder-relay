library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity instant_trip is
    generic (
        LIMIT : natural := 14796800;
        NEED  : natural := 40
    );
    port (
        clk     : in  std_logic;
        rst     : in  std_logic;
        clear   : in  std_logic;
        s_valid : in  std_logic;
        s       : in  unsigned(29 downto 0);
        trip    : out std_logic
    );
end entity;

architecture rtl of instant_trip is
    signal count : integer range 0 to NEED := 0;
begin
    trip <= '1' when count = NEED else '0';

    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' or clear = '1' then
                count <= 0;
            elsif s_valid = '1' then
                if s > LIMIT then
                    if count < NEED then
                        count <= count + 1;
                    end if;
                else
                    count <= 0;
                end if;
            end if;
        end if;
    end process;
end architecture;