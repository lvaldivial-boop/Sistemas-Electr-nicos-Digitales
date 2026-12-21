-- video_gen.vhd : generador de video 640x480 (800x525 totales).
-- Se actualiza solo cuando en = '1' (una vez por pixel; en = 25 MHz).
-- Sincronias activas en bajo. Salidas registradas (misma latencia para todas).
--   SW[2:0] patron: 000 barras, 001 rejilla, 010 degradado, 011 color solido
--                   (SW3 = rojo, SW4 = verde, SW5 = azul), otros: negro
--   SW[7]   cuadro de 40x40 (rojo) sobre el patron
--   KEY1 izquierda, KEY2 derecha, KEY3 baja (sube si SW6 = 1)
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity video_gen is
  port (
    clk   : in  std_logic;
    rst_n : in  std_logic;
    en    : in  std_logic;
    sw    : in  std_logic_vector(9 downto 0);
    key   : in  std_logic_vector(3 downto 1);
    hs    : out std_logic;
    vs    : out std_logic;
    de    : out std_logic;
    rgb   : out std_logic_vector(23 downto 0)
  );
end entity;

architecture rtl of video_gen is
  signal h    : integer range 0 to 799 := 0;
  signal v    : integer range 0 to 524 := 0;
  signal sq_x : integer range 0 to 640 := 300;
  signal sq_y : integer range 0 to 480 := 220;
  signal px   : std_logic_vector(23 downto 0);
begin
  -- color del pixel (h, v) segun el patron
  process(h, v, sw, sq_x, sq_y)
    variable r, g, b : std_logic_vector(7 downto 0);
    variable gv      : integer;
  begin
    r := x"00"; g := x"00"; b := x"00";
    case sw(2 downto 0) is
      when "000" =>                                   -- ocho barras de color
        if    h < 80  then r := x"FF"; g := x"FF"; b := x"FF";
        elsif h < 160 then r := x"FF"; g := x"FF"; b := x"00";
        elsif h < 240 then r := x"00"; g := x"FF"; b := x"FF";
        elsif h < 320 then r := x"00"; g := x"FF"; b := x"00";
        elsif h < 400 then r := x"FF"; g := x"00"; b := x"FF";
        elsif h < 480 then r := x"FF"; g := x"00"; b := x"00";
        elsif h < 560 then r := x"00"; g := x"00"; b := x"FF";
        end if;
      when "001" =>                                   -- rejilla cada 40 pixeles
        if (h mod 40) = 0 or (v mod 40) = 0 then
          r := x"FF"; g := x"FF"; b := x"FF";
        end if;
      when "010" =>                                   -- degradado horizontal
        gv := (h * 51) / 128;
        if gv > 255 then gv := 255; end if;
        r := std_logic_vector(to_unsigned(gv, 8));
        g := r; b := r;
      when "011" =>                                   -- color solido
        r := (others => sw(3)); g := (others => sw(4)); b := (others => sw(5));
      when others =>
        null;
    end case;
    if sw(7) = '1' and h >= sq_x and h < sq_x + 40 and v >= sq_y and v < sq_y + 40 then
      r := x"FF"; g := x"00"; b := x"00";
    end if;
    px <= r & g & b;
  end process;

  process(clk)
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        h <= 0; v <= 0; sq_x <= 300; sq_y <= 220;
        hs <= '1'; vs <= '1'; de <= '0'; rgb <= (others => '0');
      elsif en = '1' then
        -- contadores
        if h = 799 then
          h <= 0;
          if v = 524 then v <= 0; else v <= v + 1; end if;
        else
          h <= h + 1;
        end if;
        -- salidas registradas a partir de los contadores actuales
        if h >= 656 and h < 752 then hs <= '0'; else hs <= '1'; end if;
        if v >= 490 and v < 492 then vs <= '0'; else vs <= '1'; end if;
        if h < 640 and v < 480 then
          de <= '1'; rgb <= px;
        else
          de <= '0'; rgb <= (others => '0');
        end if;
        -- movimiento del cuadro, una vez por cuadro
        if h = 0 and v = 480 then
          if key(1) = '0' and sq_x >= 4 then
            sq_x <= sq_x - 4;
          elsif key(2) = '0' and sq_x <= 596 then
            sq_x <= sq_x + 4;
          end if;
          if key(3) = '0' then
            if sw(6) = '0' then
              if sq_y <= 436 then sq_y <= sq_y + 4; end if;
            else
              if sq_y >= 4 then sq_y <= sq_y - 4; end if;
            end if;
          end if;
        end if;
      end if;
    end if;
  end process;
end architecture;
