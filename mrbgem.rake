MRuby::Gem::Specification.new('picoruby-lsm6ds3') do |spec|
  spec.license = 'MIT'
  spec.author  = '0x6b'
  spec.summary = 'LSM6DS3 6-axis IMU driver for PicoRuby'

  spec.add_dependency 'picoruby-i2c'
end
