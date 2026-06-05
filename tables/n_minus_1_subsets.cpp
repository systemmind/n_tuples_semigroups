/*************************************************
 * This file loads sorted semigroups file, takes
 * each semigroups, makes n-1 subsets of indexes
 * from it, collect all such n-1 tuples to the 
 * vector, sorts indexes and this vector, remove
 * duplicates and saves this vector to the file.
 ************************************************/


#include <iostream>
#include <cstdint>
#include <array>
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
  auto input_file = semigroupsSortedIndexesFile<SET_SIZE, TABLES_COUNT>();
  std::cout << "load " << TABLES_COUNT << "-tuple semigroups tables indexes from file " << input_file << std::endl;

  auto n_semigroups = read_vector_of_arrays<TABLES_COUNT>(input_file);

  std::cout << TABLES_COUNT << "-semigroups (set size = " << SET_SIZE << ") count: " << n_semigroups.size() << std::endl;

  std::vector<std::array<uint32_t, TABLES_COUNT-1>> out_semigroups;

  for (auto& semigroup : n_semigroups)
    for (uint32_t i=0; i < TABLES_COUNT; ++i)
      for (uint32_t j=i+1; j < TABLES_COUNT; ++j)
      {
        #if TABLES_COUNT > 3
        for (uint32_t k=j+1; k < TABLES_COUNT; ++k)
        {
        #endif
        #if TABLES_COUNT > 4
        for (uint32_t l=k+1; l < TABLES_COUNT; ++l)
        {
        #endif
        #if TABLES_COUNT > 5
        #error Not defined
        #endif

        out_semigroups.push_back({
            semigroup[i]
          , semigroup[j]
          #if TABLES_COUNT > 3
          , semigroup[k]
          #endif
          #if TABLES_COUNT > 4
          , semigroup[l]
          #endif
          #if TABLES_COUNT > 5
          #error Not defined
          #endif
        });

        #if TABLES_COUNT > 3
        }
        #endif
        #if TABLES_COUNT > 4
        }
        #endif
        #if TABLES_COUNT > 5
        #error Not defined
        #endif
      }

  std::cout << "("  << TABLES_COUNT - 1 <<  ")-subsets count: " << out_semigroups.size() << std::endl;

  std::cout << "sort each subset" << std::endl;
  for (auto& subset : out_semigroups)
    std::sort(subset.begin(), subset.end());

  std::cout << "sort all ("  << TABLES_COUNT - 1 <<  ")-subsets" << std::endl;
  std::sort(out_semigroups.begin(), out_semigroups.end());

  std::cout << "remove duplicates from ("  << TABLES_COUNT - 1 <<  ")-subsets" << std::endl;
  auto last = std::unique(out_semigroups.begin(), out_semigroups.end());
  out_semigroups.erase(last, out_semigroups.end());

  std::cout << "unique ("  << TABLES_COUNT - 1 <<  ")-subsets size: " << out_semigroups.size() << std::endl;

  auto out_file = subsetsIndexesFile<SET_SIZE, TABLES_COUNT-1>();
  std::cout << "save result to " << out_file << std::endl;

  write_vector_of_arrays(out_semigroups, out_file);

  return 0;
}
