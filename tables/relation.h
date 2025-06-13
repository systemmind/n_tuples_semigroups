
template<class T>
bool check_relation(size_t sz, const T& r, const T& s, const T& i, const T& j)
{
  for (G::size_type x = 0; x < sz; ++x)
    for (G::size_type y = 0; y < sz; ++y)
      for (G::size_type z = 0; z < sz; ++z)
        if (s[r[x][y]][z] != i[x][j[y][z]])
          return false;

  return true;
}
