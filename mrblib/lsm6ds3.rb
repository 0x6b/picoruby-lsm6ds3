require "i2c"

class LSM6DS3
  # I2C addresses (determined by SDO/SA0 pin)
  ADDRESS_LOW  = 0x6A  # SDO/SA0 = GND
  ADDRESS_HIGH = 0x6B  # SDO/SA0 = VDD

  # Device identification
  REG_WHO_AM_I = 0x0F
  DEVICE_ID_LSM6DS3    = 0x69
  DEVICE_ID_LSM6DS3TR  = 0x6A

  # Control registers
  REG_CTRL1_XL = 0x10  # Accelerometer: ODR[7:4] | FS_XL[3:2] | BW_XL[1:0]
  REG_CTRL2_G  = 0x11  # Gyroscope:     ODR[7:4] | FS_G[3:2]  | FS_125[1] | 0[0]
  REG_CTRL3_C  = 0x12  # boot|bdu|h_lactive|pp_od|sim|if_inc|ble|sw_reset

  # Status register
  REG_STATUS = 0x1E  # bit0: xlda, bit1: gda, bit2: tda

  # Output registers
  REG_OUT_TEMP_L = 0x20
  REG_OUTX_L_G  = 0x22  # Gyroscope output start (6 bytes)
  REG_OUTX_L_XL = 0x28  # Accelerometer output start (6 bytes)

  # Accelerometer full-scale (FS_XL, 2-bit, non-sequential encoding)
  ACC_RANGE_2G  = 0  # ±2g
  ACC_RANGE_16G = 1  # ±16g
  ACC_RANGE_4G  = 2  # ±4g
  ACC_RANGE_8G  = 3  # ±8g

  # Gyroscope full-scale (3-bit: FS_G[1:0] | FS_125)
  GYR_RANGE_250DPS  = 0  # 0b000
  GYR_RANGE_125DPS  = 1  # 0b001 (FS_125 = 1)
  GYR_RANGE_500DPS  = 2  # 0b010
  GYR_RANGE_1000DPS = 4  # 0b100
  GYR_RANGE_2000DPS = 6  # 0b110

  # Output data rates (4-bit, shared between accel and gyro)
  ODR_POWER_DOWN = 0
  ODR_12_5HZ     = 1
  ODR_26HZ       = 2
  ODR_52HZ       = 3
  ODR_104HZ      = 4
  ODR_208HZ      = 5
  ODR_416HZ      = 6
  ODR_833HZ      = 7
  ODR_1660HZ     = 8

  # Accelerometer sensitivity in mg/LSB (datasheet Table 3)
  ACC_SENSITIVITY = {
    ACC_RANGE_2G  => 0.061,
    ACC_RANGE_4G  => 0.122,
    ACC_RANGE_8G  => 0.244,
    ACC_RANGE_16G => 0.488
  }

  # Gyroscope sensitivity in mdps/LSB (datasheet Table 4)
  GYR_SENSITIVITY = {
    GYR_RANGE_125DPS  => 4.375,
    GYR_RANGE_250DPS  => 8.75,
    GYR_RANGE_500DPS  => 17.50,
    GYR_RANGE_1000DPS => 35.0,
    GYR_RANGE_2000DPS => 70.0
  }

  attr_reader :address, :acc_range, :gyr_range

  def initialize(i2c, address: nil, acc_range: ACC_RANGE_4G, gyr_range: GYR_RANGE_250DPS, odr: ODR_104HZ)
    @i2c = i2c
    @address = address || detect_address
    @acc_range = acc_range
    @gyr_range = gyr_range
    @odr = odr

    verify_device_id
    configure(acc_range, gyr_range, odr)
  end

  # Returns [ax, ay, az] in g
  def read_acceleration
    data = read_registers(REG_OUTX_L_XL, 6)
    ax_raw = to_signed16(data[0] | (data[1] << 8))
    ay_raw = to_signed16(data[2] | (data[3] << 8))
    az_raw = to_signed16(data[4] | (data[5] << 8))

    mg = ACC_SENSITIVITY[@acc_range]
    [ax_raw * mg / 1000.0, ay_raw * mg / 1000.0, az_raw * mg / 1000.0]
  end

  # Returns [gx, gy, gz] in dps
  def read_gyroscope
    data = read_registers(REG_OUTX_L_G, 6)
    gx_raw = to_signed16(data[0] | (data[1] << 8))
    gy_raw = to_signed16(data[2] | (data[3] << 8))
    gz_raw = to_signed16(data[4] | (data[5] << 8))

    mdps = GYR_SENSITIVITY[@gyr_range]
    [gx_raw * mdps / 1000.0, gy_raw * mdps / 1000.0, gz_raw * mdps / 1000.0]
  end

  # Returns { acceleration: [ax, ay, az], gyroscope: [gx, gy, gz], temperature: t }
  # Reads 14 bytes from OUT_TEMP_L (temp 2 + gyro 6 + accel 6) in one transaction
  def read_all
    data = read_registers(REG_OUT_TEMP_L, 14)

    temp_raw = to_signed16(data[0] | (data[1] << 8))
    gx_raw = to_signed16(data[2]  | (data[3]  << 8))
    gy_raw = to_signed16(data[4]  | (data[5]  << 8))
    gz_raw = to_signed16(data[6]  | (data[7]  << 8))
    ax_raw = to_signed16(data[8]  | (data[9]  << 8))
    ay_raw = to_signed16(data[10] | (data[11] << 8))
    az_raw = to_signed16(data[12] | (data[13] << 8))

    mg   = ACC_SENSITIVITY[@acc_range]
    mdps = GYR_SENSITIVITY[@gyr_range]

    {
      acceleration: [ax_raw * mg / 1000.0, ay_raw * mg / 1000.0, az_raw * mg / 1000.0],
      gyroscope: [gx_raw * mdps / 1000.0, gy_raw * mdps / 1000.0, gz_raw * mdps / 1000.0],
      temperature: 25.0 + temp_raw / 256.0
    }
  end

  # Returns temperature in degrees Celsius
  # Offset: 0 LSB = 25°C, sensitivity: 256 LSB/°C
  def read_temperature
    data = read_registers(REG_OUT_TEMP_L, 2)
    raw = to_signed16(data[0] | (data[1] << 8))
    25.0 + raw / 256.0
  end

  def reset
    write_register(REG_CTRL3_C, 0x01)  # SW_RESET
    sleep_ms 10
  end

  private

  def detect_address
    [ADDRESS_LOW, ADDRESS_HIGH].each do |addr|
      begin
        @i2c.read(addr, 1, REG_WHO_AM_I)
        return addr
      rescue
        # Try next address
      end
    end
    raise "LSM6DS3/LSM6DS3TR not found at 0x6A or 0x6B"
  end

  def verify_device_id
    id = read_registers(REG_WHO_AM_I, 1)[0]
    unless id == DEVICE_ID_LSM6DS3 || id == DEVICE_ID_LSM6DS3TR
      raise "Invalid device ID: 0x#{id.to_s(16)} (expected 0x69 or 0x6A)"
    end
  end

  def configure(acc_range, gyr_range, odr)
    # Software reset
    write_register(REG_CTRL3_C, 0x01)
    sleep_ms 10

    # Enable BDU (block data update) and IF_INC (register address auto-increment)
    write_register(REG_CTRL3_C, 0x44)
    sleep_ms 1

    # CTRL1_XL: ODR_XL[7:4] | FS_XL[3:2] | BW_XL[1:0] (BW_XL = 0)
    write_register(REG_CTRL1_XL, (odr << 4) | (acc_range << 2))
    sleep_ms 1

    # CTRL2_G: ODR_G[7:4] | FS_G[3:2] | FS_125[1] | 0[0]
    write_register(REG_CTRL2_G, (odr << 4) | (gyr_range << 1))
    sleep_ms 1
  end

  def write_register(reg, value)
    @i2c.write(@address, reg.chr + value.chr)
  end

  def read_registers(reg, len)
    @i2c.read(@address, len, reg).bytes
  end

  def to_signed16(value)
    value > 32767 ? value - 65536 : value
  end
end
