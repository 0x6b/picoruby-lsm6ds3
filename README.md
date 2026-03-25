# picoruby-lsm6ds3

[LSM6DS3/LSM6DS3TR-C](https://www.lcsc.com/datasheet/C95230.pdf) 6-axis IMU (accelerometer + gyroscope) with temperature driver for PicoRuby. Supports both LSM6DS3 (WHO_AM_I: 0x69) and LSM6DS3TR-C (WHO_AM_I: 0x6A).

## Wiring

| LSM6DS3/LSM6DS3TR-C | RP2040    |
| ------------------- | --------- |
| 3V3                 | 3V3 (OUT) |
| GND                 | GND       |
| SDA                 | GP4       |
| SCL                 | GP5       |

SAO pin determines the I2C address: LOW = 0x6A, HIGH = 0x6B. The driver auto-detects both.

## Installation

Add the following line to your PicoRuby build configuration:

```ruby
conf.gem github: '0x6b/picoruby-lsm6ds3'
```

## Usage

```ruby
require 'i2c'
require 'lsm6ds3'

i2c = I2C.new(unit: :RP2040_I2C0, sda_pin: 4, scl_pin: 5, frequency: 400_000)
imu = LSM6DS3.new(i2c)

loop do
  data = imu.read_all
  # Read acceleration [ax, ay, az] in g
  a = data[:acceleration]
  # Read gyroscope [gx, gy, gz] in dps
  g = data[:gyroscope]
  # Read temperature in °C
  t = data[:temperature]
  puts "acc: #{a[0]}, #{a[1]}, #{a[2]}  gyr: #{g[0]}, #{g[1]}, #{g[2]}  temp: #{t}"
  sleep 0.1
end
```

### Configuration

```ruby
imu = LSM6DS3.new(
  i2c,
  address:   0x6A,                      # or 0x6B, default: auto-detect
  acc_range: LSM6DS3::ACC_RANGE_8G,     # default: ACC_RANGE_4G
  gyr_range: LSM6DS3::GYR_RANGE_500DPS, # default: GYR_RANGE_250DPS
  odr:       LSM6DS3::ODR_208HZ         # default: ODR_104HZ
)
```

#### Accelerometer ranges

| Constant        | Range         |
| --------------- | ------------- |
| `ACC_RANGE_2G`  | ±2g           |
| `ACC_RANGE_4G`  | ±4g (default) |
| `ACC_RANGE_8G`  | ±8g           |
| `ACC_RANGE_16G` | ±16g          |

#### Gyroscope ranges

| Constant            | Range              |
| ------------------- | ------------------ |
| `GYR_RANGE_125DPS`  | ±125 dps           |
| `GYR_RANGE_250DPS`  | ±250 dps (default) |
| `GYR_RANGE_500DPS`  | ±500 dps           |
| `GYR_RANGE_1000DPS` | ±1000 dps          |
| `GYR_RANGE_2000DPS` | ±2000 dps          |

#### Output data rates

| Constant     | Rate             |
| ------------ | ---------------- |
| `ODR_12_5HZ` | 12.5 Hz          |
| `ODR_26HZ`   | 26 Hz            |
| `ODR_52HZ`   | 52 Hz            |
| `ODR_104HZ`  | 104 Hz (default) |
| `ODR_208HZ`  | 208 Hz           |
| `ODR_416HZ`  | 416 Hz           |
| `ODR_833HZ`  | 833 Hz           |
| `ODR_1660HZ` | 1.66 kHz         |

## License

MIT. See [LICENSE](LICENSE) for details.
