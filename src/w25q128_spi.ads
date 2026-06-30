with Nor_Flash_Types;
with MT;
with System.Storage_Elements; use System.Storage_Elements;

generic
   type Spi_Device is limited private;
   type Gpio_Pin   is private;

   --  SPI data plane -- signatures match Spi_Interface.Write / Read exactly.
   with procedure Spi_Write_Bytes
     (Dev     : in out Spi_Device;
      Buf     :        Storage_Array);

   with procedure Spi_Read_Bytes
      (Dev      : in out Spi_Device;
      Buf      :    out Storage_Array);

   --  GPIO chip select.
   with procedure Pin_Set   (Pin : Gpio_Pin);  --  CS high -- deassert
   with procedure Pin_Clear (Pin : Gpio_Pin);  --  CS low  -- assert

package W25Q128_Spi is

   type Device is limited private;

   --  Construct a W25Q128 device from an open SPI bus and a CS pin.
   --  The SPI object must outlive the Device.
   --  The SPI bus must be open before calling Nor_Flash_Interface.Open.
   function Make_Device
     (Spi : access Spi_Device;
      CS  : Gpio_Pin) return Device;

   ------------------------------------------------------------
   --  Bus_* primitives for Nor_Flash_Control / Nor_Flash_Data /
   --  Nor_Flash_Interface instantiation.
   --  Each procedure owns its CS framing.
   ------------------------------------------------------------

   procedure Bus_Command
     (Dev : in out Device;
      Cmd :        MT.UInt8);

   procedure Bus_Command_Address
     (Dev  : in out Device;
      Cmd  :        MT.UInt8;
      Addr :        Nor_Flash_Types.Nor_Address);

   procedure Bus_Read_Status
     (Dev    : in out Device;
      Status :    out MT.UInt8);

   procedure Bus_Command_Read
     (Dev  : in out Device;
      Cmd  :        MT.UInt8;
      Data :    out Storage_Array);

   procedure Bus_Write
     (Dev          : in out Device;
      Cmd          :        MT.UInt8;
      Addr         :        Nor_Flash_Types.Nor_Address;
      Dummy_Cycles :        Natural;
      Data         :        Storage_Array);

   procedure Bus_Read
     (Dev          : in out Device;
      Cmd          :        MT.UInt8;
      Addr         :        Nor_Flash_Types.Nor_Address;
      Dummy_Cycles :        Natural;
      Data         :    out Storage_Array);

   ------------------------------------------------------------
   --  Device-specific formals for Nor_Flash_Control
   ------------------------------------------------------------

   function Expected_Config
     (Dev : Device) return Nor_Flash_Types.Nor_Config;

   function Read_SR2
      (Dev : Device) return MT.UInt8;

   procedure Write_Status
     (Dev : in out Device;
      SR1 :        MT.UInt8;
      SR2 :        MT.UInt8);

private

   type Spi_Device_Ptr is access all Spi_Device;

   type Device is limited record
      Spi : Spi_Device_Ptr;
      CS  : Gpio_Pin;
   end record;

end W25Q128_Spi;
