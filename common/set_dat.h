#pragma once
#include <fstream>
#include <set>
#include <array>
#include <string>
#include <type_traits>
#include <cstdint>


// Проверка, что тип можно безопасно сериализовать побайтно
template<typename T>
constexpr bool is_trivially_bytecopyable_v =
    std::is_trivial_v<T> && std::is_standard_layout_v<T>;

// Сохраняет set в бинарный файл.
// Set - тип std::set<T>
// filename - имя файла
template<typename Set>
void save_set(const Set& s, const std::string& filename)
{
  using Elem = typename Set::value_type;
  static_assert(is_trivially_bytecopyable_v<Elem>, "Element type must be trivially byte copyable");

  std::ofstream ofs(filename, std::ios::binary);
  if (!ofs)
    throw std::runtime_error("Unable to open file for writing: " + filename);

  size_t size = s.size();
  ofs.write(reinterpret_cast<const char*>(&size), sizeof(size));
  for (const auto& elem : s)
    ofs.write(reinterpret_cast<const char*>(&elem), sizeof(Elem));
}

// Загружает set из бинарного файла.
// Set - тип std::set<T>
// filename - имя файла
template<typename Set>
Set load_set(const std::string& filename)
{
    using Elem = typename Set::value_type;
    static_assert(is_trivially_bytecopyable_v<Elem>, "Element type must be trivially byte copyable");

    std::ifstream ifs(filename, std                  ::ios::binary);
    if (!ifs)
      throw std::runtime_error("Unable to open file for reading: " + filename);

    size_t size = 0;
    ifs.read(reinterpret_cast<char*>(&size), sizeof(size));
    Set s;
    for (size_t i = 0; i < size; ++i)
    {
      Elem elem;
      ifs.read(reinterpret_cast<char*>(&elem), sizeof(Elem));
      if (!ifs) throw std::runtime_error("Error reading element from file: " + filename);
      s.insert(elem);
    }

    return s;
}