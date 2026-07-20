#pragma once
#include <vector>
#include <array>
#include <cstdint>
#include <fstream>
#include <stdexcept>

// Записать массив в бинарный файл
template <size_t N>
void write_vector_of_arrays(const std::vector<std::array<uint32_t, N>>& vec, const std::string& filename) {
    std::ofstream ofs(filename, std::ios::binary);
    if (!ofs) throw std::runtime_error("Cannot open file for writing");

    // Сохраняем размер вектора
    uint64_t size = vec.size();
    ofs.write(reinterpret_cast<const char*>(&size), sizeof(size));

    // Записываем все данные
    ofs.write(reinterpret_cast<const char*>(vec.data()), vec.size() * N * sizeof(uint32_t));
}

// Прочитать массив из бинарного файла
template <size_t N>
std::vector<std::array<uint32_t, N>> read_vector_of_arrays(const std::string& filename) {
    std::ifstream ifs(filename, std::ios::binary);
    if (!ifs) throw std::runtime_error("Cannot open file for reading");

    // Читаем размер вектора
    uint64_t size = 0;
    ifs.read(reinterpret_cast<char*>(&size), sizeof(size));

    std::vector<std::array<uint32_t, N>> vec(size);
    if (size > 0) {
        ifs.read(reinterpret_cast<char*>(vec.data()), size * N * sizeof(uint32_t));
    }
    return vec;
}