#include <fstream>
#include <stdexcept>
#include <vector>
#include <array>


template<typename T, std::size_t N, std::size_t M>
auto load_array(const std::string& filename) {
  static_assert(std::is_trivially_copyable<T>::value, "load_array: T must be trivially copyable");

  std::ifstream ifs(filename, std::ios::binary);
  if (!ifs)
    throw std::runtime_error("could not open file");

  // Get vector size
  std::size_t vec_size = 0;
  ifs.read(reinterpret_cast<char*>(&vec_size), sizeof(vec_size));
  if (!ifs)
    throw std::runtime_error("could not get vector size");

  std::vector<std::array<std::array<T, M>, N>> arr(vec_size);

  if (vec_size > 0)
  {
    ifs.read(reinterpret_cast<char*>(arr.data()), sizeof(T) * N * M * vec_size);
    if (!ifs) {
      throw std::runtime_error("could not read array data");
    }
  }

  return arr;
}

template<typename T, std::size_t N, std::size_t M>
void save_array(const std::vector<std::array<std::array<T, M>, N>>& arr, const std::string& filename)
{
  static_assert(std::is_trivially_copyable<T>::value, "save_array: T must be trivially copyable");

  std::ofstream ofs(filename, std::ios::binary);
  if (!ofs)
    throw std::runtime_error("could not open file");

  std::size_t vec_size = arr.size();
  ofs.write(reinterpret_cast<const char*>(&vec_size), sizeof(vec_size));

  if (vec_size > 0)
    ofs.write(reinterpret_cast<const char*>(arr.data()), sizeof(T) * N * M * vec_size);
}
