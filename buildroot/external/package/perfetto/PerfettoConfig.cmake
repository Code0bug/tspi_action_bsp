include(CMakeFindDependencyMacro)
find_dependency(Threads)
if(NOT TARGET Perfetto::perfetto)
    get_filename_component(_perfetto_prefix "${CMAKE_CURRENT_LIST_DIR}/../../.." ABSOLUTE)
    add_library(Perfetto::perfetto SHARED IMPORTED)
    set_target_properties(Perfetto::perfetto PROPERTIES
        IMPORTED_LOCATION "${_perfetto_prefix}/lib/libperfetto.so"
        INTERFACE_COMPILE_DEFINITIONS PERFETTO_SDK_SHLIB
        INTERFACE_INCLUDE_DIRECTORIES "${_perfetto_prefix}/include"
        INTERFACE_COMPILE_FEATURES cxx_std_17
        INTERFACE_LINK_LIBRARIES "Threads::Threads;${CMAKE_DL_LIBS}")
    unset(_perfetto_prefix)
endif()
