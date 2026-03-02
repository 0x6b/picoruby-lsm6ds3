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
