#include <iostream>
#include <algorithm>
#include "../common/array_dat.h"


int main(int argc, char** argv)
{
  if (argc < 2)
  {
    std::cerr << "file name of unordered tables is reauired" << std::endl;
    return -1;
  }

  auto input_file = std::string(argv[1]);

  std::cout << "load tables from file " << input_file << std::endl;

  auto tables = load_array<uint8_t, SET_SIZE, SET_SIZE>(input_file);
  
  std::cout << "vector loaded, size=" << tables.size() << std::endl;

  std::sort(tables.begin(), tables.end());

  std::string to_remove = "_unsorted";
  size_t pos = input_file.find(to_remove);

  if (pos == std::string::npos)
  {
    std::cerr << "input filename does not containe _unsorted_ substring" << std::endl;
    return -1;
  }

  input_file.erase(pos, to_remove.length());

  std::cout << "save tables to files" << std::endl;

  save_array(tables, input_file);

  return 0;
}
