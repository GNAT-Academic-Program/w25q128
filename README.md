# w25q128

W25Q128 SPI NOR flash driver for bare-metal Ada applications.

## Overview

`w25q128` provides a driver for the Winbond W25Q128 SPI NOR flash memory (128 Mbit / 16 MB). It implements the `nor_flash_generic` interface over SPI, providing chip-specific commands and configuration.

## Features

- W25Q128 chip-specific commands
- SPI communication protocol
- 128 Mbit (16 MB) capacity
- 256-byte page programming
- 4KB sector erase
- Chip select management

## API

```ada
generic
   type Spi_Device is limited private;
   type Gpio_Pin   is private;
   with procedure Spi_Write_Bytes (Dev : in out Spi_Device; Buf : Storage_Array);
   with procedure Spi_Read_Bytes (Dev : in out Spi_Device; Buf : out Storage_Array);
   with procedure Pin_Set (Pin : Gpio_Pin);
   with procedure Pin_Clear (Pin : Gpio_Pin);

package W25Q128_Spi is
   type Device is limited private;
   function Make_Device (Spi : access Spi_Device; CS : Gpio_Pin) return Device;
   -- Bus operations for nor_flash_generic instantiation
   procedure Bus_Command (Dev : in out Device; Cmd : MT.UInt8);
   procedure Bus_Command_Address (Dev : in out Device; Cmd : MT.UInt8; Addr : Nor_Flash_Types.Nor_Address);
   -- ... additional bus operations
   function Expected_Config (Dev : Device) return Nor_Flash_Types.Nor_Config;
end W25Q128_Spi;
```

## Integration

```toml
[[depends-on]]
w25q128 = "^0.1.0"
```

## Dependencies

- `nor_flash_generic` - NOR flash interface
- `spi_generic` - SPI bus interface
- `gpio_generic` - GPIO interface (for chip select)

## License

MIT OR Apache-2.0 WITH LLVM-exception
