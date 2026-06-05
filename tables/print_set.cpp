#include <iostream>
#include "../common/set_dat.h"
#include "defs.h"

#ifndef SET_SIZE
#define SET_SIZE 3
#endif

#ifndef TABLES_COUNT
#define TABLES_COUNT 2
#endif

typedef std::set<std::array<TableType<SET_SIZE>::type, TABLES_COUNT>> SetType;


int main(int argc, char** argv)
{
  std::string filename(argv[1]);
  auto set = load_set<SetType>(filename);

  for (auto& g : set)
  {
    std::cout << "---" << std::endl;
    for (auto& t : g)
    {
      for (auto& row : t)
      {
        for (auto v : row)
          std::cout << (uint16_t)v;
        
        std::cout << std::endl;
      }
      std::cout << std::endl;
    }
  }

  std::cout << "set size=" << set.size() << std::endl;

  return 0;
}
