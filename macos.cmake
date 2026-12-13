include("${CMAKE_CURRENT_LIST_DIR}/../../base/cmake/ExternalPort.cmake")
external_port_source(openssl "${OPENSSL_SOURCE_DIR}" "${OPENSSL_URL}" "${archive_hash}" upstream_source)
find_program(openssl_perl perl REQUIRED)
find_program(openssl_make make REQUIRED)

if(CMAKE_BUILD_TYPE STREQUAL "Debug")
    set(build_mode --debug)
else()
    set(build_mode --release)
endif()
if(NOT OPENSSL_ASM)
    set(assembly no-asm)
endif()
set(deployment_flags -isysroot "${CMAKE_OSX_SYSROOT}")
if(CMAKE_OSX_DEPLOYMENT_TARGET)
    list(APPEND deployment_flags "-mmacosx-version-min=${CMAKE_OSX_DEPLOYMENT_TARGET}")
endif()

set(architectures ${CMAKE_OSX_ARCHITECTURES})
list(SORT architectures)
foreach(architecture IN LISTS architectures)
    if(architecture STREQUAL "arm64")
        set(platform darwin64-arm64-cc)
    elseif(architecture STREQUAL "x86_64")
        set(platform darwin64-x86_64-cc)
    else()
        message(FATAL_ERROR "Unsupported OpenSSL macOS architecture: ${architecture}")
    endif()
    set(sdk "${CMAKE_CURRENT_BINARY_DIR}/sdk-${architecture}")
    ExternalProject_Add(openssl_${architecture}
        SOURCE_DIR "${upstream_source}"
        DOWNLOAD_COMMAND ""
        CONFIGURE_COMMAND "${CMAKE_COMMAND}" -E env "CC=${CMAKE_C_COMPILER}"
            "${openssl_perl}" "<SOURCE_DIR>/Configure" "${platform}" "${build_mode}"
            shared no-tests no-apps no-module ${assembly}
            "--prefix=${sdk}" --libdir=lib --openssldir=/etc/ssl
            ${deployment_flags} ${OPENSSL_EXTRA_CONFIGURE_ARGS}
        BUILD_COMMAND "${openssl_make}" "-j${OPENSSL_JOBS}" build_libs
        INSTALL_COMMAND "${openssl_make}" install_dev
        LOG_CONFIGURE ON LOG_BUILD ON LOG_INSTALL ON LOG_OUTPUT_ON_FAILURE ON)
    list(APPEND slice_targets openssl_${architecture})
    list(APPEND sdk_roots "${sdk}")
endforeach()

set(payload "${CMAKE_CURRENT_BINARY_DIR}/payload")
add_custom_target(openssl_build ALL
    COMMAND "${CMAKE_COMMAND}" "-DPAYLOAD=${payload}"
        "-DSDK_ROOTS=${sdk_roots}" "-DCOMPONENTS=crypto;ssl"
        -P "${CMAKE_CURRENT_LIST_DIR}/../../base/cmake/StageMacOSSDK.cmake"
    DEPENDS ${slice_targets}
    VERBATIM)
foreach(directory IN ITEMS binary library)
    install(FILES "${payload}/libcrypto.dylib" "${payload}/libssl.dylib" DESTINATION "${directory}")
endforeach()
install(DIRECTORY "${payload}/include/openssl" DESTINATION include)
