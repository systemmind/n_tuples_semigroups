#pragma once

__device__ inline bool check_relation_gpu(size_t sz, uint8_t* r, uint8_t* s, uint8_t* i, uint8_t* j)
{
  for (uint8_t x = 0; x < sz; ++x)
    for (uint8_t y = 0; y < sz; ++y)
      for (uint8_t z = 0; z < sz; ++z)
        if ( *(s + (*(r+x*sz+y))*sz + z) != *(i + x*sz + *(j+y*sz+z)) )
          return false;

  return true;
}
