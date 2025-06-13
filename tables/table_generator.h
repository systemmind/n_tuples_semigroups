#include <set>
#include <iostream>
#include <algorithm>
#include "defs.h"
#include "relation.h"


template<size_t sz>
struct TableGenerator
{
  typedef typename TableType<sz>::type TableTypeImpl;
  typedef std::set<TableTypeImpl> TableSet;
  typedef std::vector<TableTypeImpl> TableVector;

  static inline auto generate()
  {
    G g(sz);
    TableSet result;
    auto tables = getTable<sz>();

    std::cout << "generate tables for set with " << sz << " elements" << std::endl;
    
    do
    {
      for (auto& i_tb : tables)
      {
        TableTypeImpl isomorphic_tb;
        TableTypeImpl anti_isomorphic_tb;
  
        for (size_t r = 0; r < g.size(); r++)
          for (size_t c = 0; c < g.size(); c++)
          {
            isomorphic_tb     [g[r]][g[c]] = g[i_tb[r][c]];      // generate isomorphic tables
            anti_isomorphic_tb[g[c]][g[r]] = g[i_tb[r][c]];      // generate anti-isomorphic tables
          }
  
        result.insert(isomorphic_tb);
        result.insert(anti_isomorphic_tb);
      }
    } while (std::next_permutation(g.begin(), g.end()));

    std::cout << "  size of the isomorphic groups set is " << result.size()
              << " and it is " << (result.size() == allTablesSize<sz>() ? "" : "not ") << "equal to A023814 list item"
              << std::endl;

    TableVector vect = TableVector(result.begin(), result.end());
    std::sort(vect.begin(), vect.end());
    return vect;
  }

  static inline auto generate_and_check()
  {
    auto tables = generate();
    bool result = true;
    for (auto& t : tables)
    {
      result &= check_relation(sz, t, t, t, t);
    }
  
    std::cout << "  relation is " << (result ? "" : "not ") << "satisfied for all tables" << std::endl;

    return tables;
  }
};
