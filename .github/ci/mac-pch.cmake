# Avoid repeatedly parsing Beast/Asio on the three-core runner.
# Upstream compiles this translation unit with -Os instead of Release's -O2.
set_source_files_properties("${CMAKE_SOURCE_DIR}/src/framework/luafunctions.cpp"
  PROPERTIES SKIP_PRECOMPILE_HEADERS ON)
cmake_language(DEFER CALL target_precompile_headers otclient PRIVATE
  "$<$<COMPILE_LANGUAGE:CXX>:${CMAKE_SOURCE_DIR}/src/framework/pch.h>")
