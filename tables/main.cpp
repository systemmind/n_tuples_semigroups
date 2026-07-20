#include <iostream>
#include <cstdint>
#include <fstream>
#include <stdexcept>
#include "table_generator.h"
#include "../common/array_dat.h"


int main(int argc, char** argv)
{
  std::cout << "generate isomorphic and anti-isomorphic tables" << std::endl;
  auto all_tables_2 = TableGenerator<SET_2>::generate_and_check();
  auto all_tables_3 = TableGenerator<SET_3>::generate_and_check();
  auto all_tables_4 = TableGenerator<SET_4>::generate_and_check();
  auto all_tables_5 = TableGenerator<SET_5>::generate_and_check();

  std::cout << "save tables to files" << std::endl;

  save_array(all_tables_2, "tables_2x1.dat");
  save_array(all_tables_3, "tables_3x1.dat");
  save_array(all_tables_4, "tables_4x1.dat");
  save_array(all_tables_5, "tables_5x1.dat");
}
