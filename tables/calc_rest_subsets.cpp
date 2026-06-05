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


template<uint32_t N, typename fake=void>
struct Loop
{
  static void count(auto& in_subsets)
  {
    std::cout << "loop  over " << N << " subsets" << std::endl;

    std::vector<std::array<uint32_t, N-1>> out_subsets;
    for (auto& subset : in_subsets)
      LoopHelper<N-1>::loop(subset, out_subsets, 0);

    std::cout << N-1 << "-subsets count: " << out_subsets.size() << std::endl;

    std::cout << "sort subsets" << std::endl;
    for (auto& subset : out_subsets)
      std::sort(subset.begin(), subset.end());

    std::cout << "sort all subsets" << std::endl;
    std::sort(out_subsets.begin(), out_subsets.end());

    auto last = std::unique(out_subsets.begin(), out_subsets.end());

    std::cout << "remove duplicates" << std::endl;
    out_subsets.erase(last, out_subsets.end());

    std::cout << "unique subsets " << out_subsets.size() << std::endl;

    Loop<N-1>::count(out_subsets);
  }

  private:

  template<uint32_t L, typename fake_=void>
  struct LoopHelper
  {
    template<typename ...Args>
    inline static void loop(auto& subset, auto& out_subsets, uint32_t i, Args... args)
    {
      for (uint32_t j=i; j < subset.size(); ++j)
      {
        LoopHelper<L-1>::loop(subset, out_subsets, j+1, j, args...);
      }
    }
  };

  template<typename fake_>
  struct LoopHelper<0, fake_>
  {
    template<typename ...Args>
    inline static void loop(auto& subset, auto& out_subsets, uint32_t i, Args... args)
    {
      out_subsets.push_back({subset[args]...});
    }
  };
};


template<typename fake>
struct Loop<1, fake>
{
  static void count(auto& in_subsets)
  {
    std::cout << "loop finished" << std::endl;
  }
};


int main(int argc, char** argv)
{
  auto subsets_file = subsetsIndexesFile<SET_SIZE, TABLES_COUNT>();
  std::cout << "load " << TABLES_COUNT << "-tuple subsets indexes from file " << subsets_file << std::endl;

  auto subsets = read_vector_of_arrays<TABLES_COUNT>(subsets_file);

  std::cout << TABLES_COUNT << "-tuple subsets count: " << subsets.size() << std::endl;

  Loop<TABLES_COUNT>::count(subsets);
}
