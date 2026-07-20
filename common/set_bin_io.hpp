#pragma once
#include <set>
#include <fstream>
#include <type_traits>

template<typename T>
void write_set_of_numbers_bin(const std::set<T>& s, const std::string& filename)
{
    std::ofstream os(filename, std::ios::binary);
    static_assert(std::is_trivially_copyable<T>::value, "T must be trivially copyable");
    // Write size first
    uint64_t size = s.size();
    os.write(reinterpret_cast<const char*>(&size), sizeof(size));
    // Write each element
    for (const T& val : s)
    {
        os.write(reinterpret_cast<const char*>(&val), sizeof(T));
    }
}

template<typename T>
void read_set_of_numbers_bin(std::set<T>& s, const std::string& filename)
{
    std::ifstream is(filename, std::ios::binary);
    static_assert(std::is_trivially_copyable<T>::value, "T must be trivially copyable");
    s.clear();
    uint64_t size = 0;
    is.read(reinterpret_cast<char*>(&size), sizeof(size));
    for (uint64_t i = 0; i < size; ++i)
    {
        T val;
        is.read(reinterpret_cast<char*>(&val), sizeof(T));
        s.insert(val);
    }
}