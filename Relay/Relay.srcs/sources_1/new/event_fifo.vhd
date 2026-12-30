library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity event_fifo is
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        wr_en     : in  std_logic;
        wr_code   : in  integer range 0 to 7;
        wr_sample : in  unsigned(31 downto 0);
        rd_en     : in  std_logic;
        rd_code   : out integer range 0 to 7;
        rd_sample : out unsigned(31 downto 0);
        empty     : out std_logic;
        full      : out std_logic;
        overflow  : out std_logic
    );
end entity;

architecture rtl of event_fifo is
    type event_t is record
        code   : integer range 0 to 7;
        sample : unsigned(31 downto 0);
    end record;
    type memory_t is array (0 to 15) of event_t;

    signal memory : memory_t := (others => (code => 0, sample => (others => '0')));
    signal wr_ptr : unsigned(3 downto 0) := (others => '0');
    signal rd_ptr : unsigned(3 downto 0) := (others => '0');
    signal count  : integer range 0 to 16 := 0;
begin
    empty <= '1' when count = 0 else '0';
    full  <= '1' when count = 16 else '0';

    -- The oldest event is always waiting at the output
    rd_code   <= memory(to_integer(rd_ptr)).code;
    rd_sample <= memory(to_integer(rd_ptr)).sample;

    process (clk)
        variable do_write : boolean;
        variable do_read  : boolean;
    begin
        if rising_edge(clk) then
            do_write := wr_en = '1' and count < 16;
            do_read  := rd_en = '1' and count > 0;

            if do_write then
                memory(to_integer(wr_ptr)) <= (code => wr_code, sample => wr_sample);
                wr_ptr <= wr_ptr + 1;
            end if;

            if do_read then
                rd_ptr <= rd_ptr + 1;
            end if;

            if do_write and not do_read then
                count <= count + 1;
            elsif do_read and not do_write then
                count <= count - 1;
            end if;

            -- A new event arrived with no room for it
            if wr_en = '1' and count = 16 then
                overflow <= '1';
            end if;

            if rst = '1' then
                wr_ptr   <= (others => '0');
                rd_ptr   <= (others => '0');
                count    <= 0;
                overflow <= '0';
            end if;
        end if;
    end process;
end architecture;