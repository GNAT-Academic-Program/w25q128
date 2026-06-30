with Interfaces; use Interfaces;

package body W25Q128_Spi is

   --  W25Q128 JEDEC identity (Winbond, SPI NOR, 128 Mbit)
   W25Q128_Manufacturer : constant Nor_Flash_Types.Manufacturer_Id := 16#EF#;
   W25Q128_Memory_Type  : constant Nor_Flash_Types.Memory_Type_Id  := 16#40#;
   W25Q128_Capacity     : constant Nor_Flash_Types.Capacity_Code   := 16#18#;

   ------------------------------------------------------------
   --  Internal SPI helpers
   ------------------------------------------------------------

   procedure Write_Exact
      (Dev : Device;
       Buf :        Storage_Array)
   is
   begin
      Spi_Write_Bytes (Dev.Spi.all, Buf);
   end Write_Exact;

   procedure Read_Exact
      (Dev : Device;
       Buf :    out Storage_Array)
   is
   begin
      Spi_Read_Bytes (Dev.Spi.all, Buf);
   end Read_Exact;

   --  SPI is full-duplex: every transmitted byte simultaneously receives one.
   --  Spi_Write_Bytes already performs a transfer per byte and discards RX,
   --  so TX-only phases need only a write call.
   procedure Write_And_Discard
       (Dev : Device;
        Buf :        Storage_Array)
   is
   begin
      Write_Exact (Dev, Buf);
   end Write_And_Discard;

   --  Send the 24-bit address MSB-first as three bytes, discarding RX.
   procedure Send_Address
      (Dev  : Device;
       Addr :        Nor_Flash_Types.Nor_Address)
   is
      Buf : Storage_Array (1 .. 3);
   begin
      Buf (1) := Storage_Element
         (Shift_Right (Unsigned_32 (Addr), 16) and 16#FF#);
      Buf (2) := Storage_Element
         (Shift_Right (Unsigned_32 (Addr),  8) and 16#FF#);
      Buf (3) := Storage_Element
         (Unsigned_32 (Addr)                   and 16#FF#);
      Write_And_Discard (Dev, Buf);
   end Send_Address;

   --  Send N dummy bytes (all 0xFF), discarding RX.
   procedure Send_Dummy
      (Dev   : Device;
       Count :        Natural)
   is
      Buf : constant Storage_Array
         (1 .. Storage_Offset (Count)) := (others => 16#FF#);
   begin
      if Count > 0 then
         Write_And_Discard (Dev, Buf);
      end if;
   end Send_Dummy;

   -----------------
   -- Make_Device --
   -----------------

   function Make_Device
     (Spi : access Spi_Device;
      CS  : Gpio_Pin) return Device
   is
   begin
      return Dev : Device do
         Dev.Spi := Spi_Device_Ptr (Spi);
         Dev.CS  := CS;
      end return;
   end Make_Device;

   -----------------
   -- Bus_Command --
   -----------------
   --  CS frame: [ CMD ]

   procedure Bus_Command
     (Dev : in out Device;
      Cmd :        MT.UInt8)
   is
      Buf : constant Storage_Array (1 .. 1) := (1 => Storage_Element (Cmd));
   begin
      Pin_Clear (Dev.CS);
      Write_And_Discard (Dev, Buf);
      Pin_Set   (Dev.CS);
   end Bus_Command;

   -------------------------
   -- Bus_Command_Address --
   -------------------------
   --  CS frame: [ CMD | ADDR(3) ]

   procedure Bus_Command_Address
     (Dev  : in out Device;
      Cmd  :        MT.UInt8;
      Addr :        Nor_Flash_Types.Nor_Address)
   is
      Buf : constant Storage_Array (1 .. 1) := (1 => Storage_Element (Cmd));
   begin
      Pin_Clear (Dev.CS);
      Write_And_Discard (Dev, Buf);
      Send_Address      (Dev, Addr);
      Pin_Set   (Dev.CS);
   end Bus_Command_Address;

   ---------------------
   -- Bus_Read_Status --
   ---------------------
   --  CS frame: [ 0x05 | SR1(rx) ]
   --  The READ_STATUS command is hardcoded here -- the caller never
   --  needs to vary it, and encoding it in the formal would be misleading.

   procedure Bus_Read_Status
      (Dev    : in out Device;
       Status :    out MT.UInt8)
   is
      Cmd   : constant Storage_Array (1 .. 1) := (1 => 16#05#);
      Buf   : Storage_Array (1 .. 1);
   begin
      Pin_Clear (Dev.CS);
      Write_And_Discard (Dev, Cmd);
      Read_Exact        (Dev, Buf);
      Pin_Set   (Dev.CS);
      Status := MT.UInt8 (Buf (1));
   end Bus_Read_Status;

   ----------------------
   -- Bus_Command_Read --
   ----------------------
   --  CS frame: [ CMD | DATA(rx) ]
   --  Used for JEDEC ID (0x9F): no address, no dummy, pure RX payload.

   procedure Bus_Command_Read
      (Dev  : in out Device;
       Cmd  :        MT.UInt8;
       Data :    out Storage_Array)
   is
      Buf   : constant Storage_Array (1 .. 1) := (1 => Storage_Element (Cmd));
   begin
      Pin_Clear (Dev.CS);
      Write_And_Discard (Dev, Buf);
      Read_Exact        (Dev, Data);
      Pin_Set   (Dev.CS);
   end Bus_Command_Read;

   ---------------
   -- Bus_Write --
   ---------------
   --  CS frame: [ CMD | ADDR(3) | DUMMY(n) | DATA(tx) ]

   procedure Bus_Write
     (Dev          : in out Device;
      Cmd          :        MT.UInt8;
      Addr         :        Nor_Flash_Types.Nor_Address;
      Dummy_Cycles :        Natural;
      Data         :        Storage_Array)
   is
      Buf : constant Storage_Array (1 .. 1) := (1 => Storage_Element (Cmd));
   begin
      Pin_Clear (Dev.CS);
      Write_And_Discard (Dev, Buf);
      Send_Address      (Dev, Addr);
      Send_Dummy        (Dev, Dummy_Cycles);
      Write_And_Discard (Dev, Data);
      Pin_Set   (Dev.CS);
   end Bus_Write;

   --------------
   -- Bus_Read --
   --------------
   --  CS frame: [ CMD | ADDR(3) | DUMMY(n) | DATA(rx) ]

   procedure Bus_Read
      (Dev          : in out Device;
       Cmd          :        MT.UInt8;
       Addr         :        Nor_Flash_Types.Nor_Address;
       Dummy_Cycles :        Natural;
       Data         :    out Storage_Array)
   is
      Buf   : constant Storage_Array (1 .. 1) := (1 => Storage_Element (Cmd));
   begin
      Pin_Clear (Dev.CS);
      Write_And_Discard (Dev, Buf);
      Send_Address      (Dev, Addr);
      Send_Dummy        (Dev, Dummy_Cycles);
      Read_Exact        (Dev, Data);
      Pin_Set   (Dev.CS);
   end Bus_Read;

   ---------------------
   -- Expected_Config --
   ---------------------

   function Expected_Config (Dev : Device) return Nor_Flash_Types.Nor_Config is
      pragma Unreferenced (Dev);
   begin
      return
        (Total_Size => 16#100_0000#,  --  128 Mbit = 16 MiB
         Page_Size  => 256,
         Erase_Gran => Nor_Flash_Types.Sector_4K,
         Transfer   => Nor_Flash_Types.Single,
         Protection => Nor_Flash_Types.Unprotected,
         Id         =>
           (Manufacturer => W25Q128_Manufacturer,
            Memory_Type  => W25Q128_Memory_Type,
            Capacity     => W25Q128_Capacity));
   end Expected_Config;

   --------------
   -- Read_SR2 --
   --------------
   --  CS frame: [ 0x35 | SR2(rx) ]

   function Read_SR2 (Dev : Device) return MT.UInt8 is
      Cmd     : constant Storage_Array (1 .. 1) := (1 => 16#35#);
      Buf     : Storage_Array (1 .. 1);
   begin
      Pin_Clear (Dev.CS);
      Write_And_Discard (Dev, Cmd);
      Read_Exact        (Dev, Buf);
      Pin_Set   (Dev.CS);
      return MT.UInt8 (Buf (1));
   end Read_SR2;

   ------------------
   -- Write_Status --
   ------------------
   --  CS frame: [ 0x01 | SR1 | SR2 ]
   --  Write_Enable must be issued by the caller before this procedure.

   procedure Write_Status
     (Dev : in out Device;
      SR1 :        MT.UInt8;
      SR2 :        MT.UInt8)
   is
      Buf : constant Storage_Array (1 .. 3) :=
        (1 => 16#01#,
         2 => Storage_Element (SR1),
         3 => Storage_Element (SR2));
   begin
      Pin_Clear (Dev.CS);
      Write_And_Discard (Dev, Buf);
      Pin_Set   (Dev.CS);
   end Write_Status;

end W25Q128_Spi;
