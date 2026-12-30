library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity offset_removal is
  port (
    clk          : in  std_logic;
    rst          : in  std_logic;
    sample_valid : in  std_logic;
    sample       : in  unsigned(11 downto 0);
    x_valid      : out std_logic;
    x            : out signed(12 downto 0)
  );
end entity;

architecture rtl of offset_removal is
begin
  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        x_valid <= '0';
        x       <= (others => '0');
      else
        x_valid <= sample_valid;
        if sample_valid = '1' then
          x <= signed('0' & sample) - 2048;
        end if;
      end if;
    end if;
  end process;
end architecture;