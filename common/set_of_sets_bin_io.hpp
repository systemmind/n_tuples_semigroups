#pragma once
#include <set>
#include <fstream>
#include <type_traits>

template <typename SetT>
void write_set_of_sets_bin(const SetT& data, const std::string& filename)
{
    using ValueT = typename SetT::value_type::value_type;
    static_assert(std::is_trivially_copyable_v<ValueT>,
                  "Type must be trivially copyable");

    std::ofstream ofs(filename, std::ios::binary);
    if (!ofs)
      throw std::runtime_error("Cannot open file for writing");

    // Write outer set size
    uint64_t outer_size = data.size();
    ofs.write(reinterpret_cast<const char*>(&outer_size), sizeof(outer_size));

    for (const auto& inner_set : data)
    {
        // Write inner set size
        uint64_t inner_size = inner_set.size();
        ofs.write(reinterpret_cast<const char*>(&inner_size), sizeof(inner_size));

        // Write elements of inner set
        for (const auto& elem : inner_set)
        {
            ofs.write(reinterpret_cast<const char*>(&elem), sizeof(elem));
        }
    }
}

template <size_t inner_set_size, typename SetT>
SetT read_set_of_sets_bin(const std::string& filename)
{
    using ValueT = typename SetT::value_type::value_type;
    static_assert(std::is_trivially_copyable_v<ValueT>, "Type must be trivially copyable");

    std::ifstream ifs(filename, std::ios::binary);
    if (!ifs)
      throw std::runtime_error("Cannot open file for reading");

    SetT outer;
    uint64_t outer_size = 0;
    ifs.read(reinterpret_cast<char*>(&outer_size), sizeof(outer_size));

    for (uint64_t i = 0; i < outer_size; ++i)
    {
        uint64_t inner_size = 0;
        ifs.read(reinterpret_cast<char*>(&inner_size), sizeof(inner_size));
        assert(inner_set_size == inner_size);

        typename SetT::value_type inner_set;

        for (uint64_t j = 0; j < inner_size; ++j)
        {
            ValueT elem;
            ifs.read(reinterpret_cast<char*>(&elem), sizeof(elem));
            inner_set.insert(elem);
        }

        outer.insert(std::move(inner_set));
    }

    return outer;
}