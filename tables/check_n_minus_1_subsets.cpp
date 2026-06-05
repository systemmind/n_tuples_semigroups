#include <iostream>
#include <cstdint>
#include <algorithm>
#include "../cuda/defs.h"
#include "../common/array_bin_io.hpp"


#ifndef TABLES_COUNT
#define TABLES_COUNT 4
#endif

#ifndef SET_SIZE
#define SET_SIZE 4
#endif


int main(int argc, char** argv)
{
  auto semigroups_file = semigroupsSortedIndexesFile<SET_SIZE, TABLES_COUNT>();
  std::cout << "load " << TABLES_COUNT << "-tuple semigroups tables indexes from file " << semigroups_file << std::endl;

  auto semigroups = read_vector_of_arrays<TABLES_COUNT>(semigroups_file);

  auto subset_file = subsetsIndexesFile<SET_SIZE, TABLES_COUNT>();
  std::cout << "load (" << TABLES_COUNT << ")-tuple semigroups tables indexes from file " << subset_file << std::endl;

  auto subsets = read_vector_of_arrays<TABLES_COUNT>(subset_file);

  auto semigroups_it = semigroups.begin();
  /// Semigroups must be sorted, each semigroup must be sorted and each subset must be sorted.
  uint64_t semigroups_count = 0;
  for (auto& subset : subsets)
  {
    auto it = std::find(semigroups_it, semigroups.end(), subset);
    if (it == semigroups.end())
    {
      std::cout << "semigroup not found" << std::endl;
      continue;
    }

    semigroups_it = it;
    semigroups_count++;
  }

  std::cout << "semigroups count: " << semigroups.size() << std::endl;
  std::cout << "subsets count: " << subsets.size() << std::endl;
  std::cout << "valid subsets count: " << semigroups_count << std::endl;

  return 0;
}
