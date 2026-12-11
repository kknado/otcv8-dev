# Avoid repeatedly parsing Beast/Asio on the three-core runner.
cmake_language(DEFER CALL target_precompile_headers otclient PRIVATE
  "$<$<COMPILE_LANGUAGE:CXX>:${CMAKE_SOURCE_DIR}/src/framework/pch.h>")
