#include <iostream>
#include <cstring>
#include <thread>
#include <set>
#include <cassert>
#include <cuda_runtime.h>
#include "defs.h"
#include "relation.h"
#include "../common/array_dat.h"
#include "../common/set_dat.h"


#ifndef GPU_SHADERS_COUNT
#define GPU_SHADERS_COUNT 896
#endif

#ifndef SET_SIZE
#define SET_SIZE SET_5
#endif

#define GPU_TASKS_COUNT 32768*GPU_SHADERS_COUNT
// #define GPU_TASKS_COUNT 1024*GPU_SHADERS_COUNT
//#define GPU_TASKS_COUNT 8192*GPU_SHADERS_COUNT

#ifndef TABLES_COUNT
#define TABLES_COUNT 4
#endif

#define TABLES_INDEXES_SZ TABLES_COUNT*GPU_TASKS_COUNT/*sizeof(uint32_t)*/

static uint32_t thread_tables_indexes[TABLES_INDEXES_SZ];

static std::vector<TableType<SET_SIZE>::type> all_tables;
static std::set<TableType<SET_SIZE>::type> rest_tables;

static struct GPUContext
{
  uint8_t* tables;
  uint32_t tables_sz;
  uint8_t* results;
  uint32_t results_sz;
  uint32_t* tables_indexes;
  uint32_t tables_indexes_sz;
} gpu_context;

static std::thread gpu_thread;

static uint64_t total_semigroups_count;
static std::set<std::array<TableType<SET_SIZE>::type, TABLES_COUNT>> semigroups_found;

static uint16_t total_invalid_results;

template<class T>
static auto loadTablesToGPU(size_t set_sz, const T& tables, uint8_t** deviceTables)
{
  size_t totalSize = tables.size() * set_sz * set_sz;

  uint8_t* dt = new uint8_t[totalSize];
  size_t index = 0;
  for (const auto& table : tables)
    for (const auto& row : table)
      for (uint8_t value : row)
        dt[index++] = value;

  uint8_t* result;
  cudaMalloc(&result, totalSize);
  cudaMemcpy(result, dt, totalSize, cudaMemcpyHostToDevice);

  #if SET_SIZE < 3
  std::cout << "check tables:" << std::endl;
  for (size_t t=0; t<tables.size(); t++)
  {
    for (size_t i=0; i<set_sz; i++)
    {
      for (size_t j=0; j<set_sz; j++)
      {
        std::cout << (uint16_t)*((dt + t*set_sz*set_sz) + i*set_sz + j);
      }

      std::cout << std::endl;
    }

    std::cout << std::endl;
  }
  #endif

  delete[] dt;

  *deviceTables = result;
  return totalSize;
}


void freeGPUTables()
{
  cudaFree(gpu_context.tables);
  gpu_context.tables = 0;
}


void handleGPUResults()
{
  uint8_t* results = new uint8_t[gpu_context.results_sz];
  std::memset(results, 0, gpu_context.results_sz);
  cudaMemcpy(results, gpu_context.results, gpu_context.results_sz, cudaMemcpyDeviceToHost);
  for (size_t i=0; i<gpu_context.results_sz; i++)
  {
    if (!(results[i] & 0x80) || (results[i] & 0x76))  // self-test
    {
      std::cerr << "invalid result, i=" << i << ", result=" << (uint16_t)results[i] << std::endl;
      total_invalid_results++;
      if (total_invalid_results > 9)
      {
        std::cerr << "total invalid results exceeded " << total_invalid_results << ", application terminated" << std::endl;
        std::exit(-2);
      }

      continue;
    }

    if (results[i] & 0x01)
    {
      #if SET_SIZE < 5
      std::array<TableType<SET_SIZE>::type, TABLES_COUNT> semigroup;
      size_t s=0;
      #endif
      for (size_t j=i*TABLES_COUNT; j<(i*TABLES_COUNT + TABLES_COUNT); j++)
      {
        rest_tables.insert(all_tables[thread_tables_indexes[j]]);
        #if SET_SIZE < 5
        semigroup[s++] = all_tables[thread_tables_indexes[j]];
        #endif
      }

      #if SET_SIZE < 5
      semigroups_found.insert(semigroup);
      #endif

      total_semigroups_count++;
    }
  }

  #if SET_SIZE < 3
  std::cout << "check results" << std::endl;
  for (size_t i=0; i<gpu_context.results_sz; i++)
    std::cout << (uint16_t)results[i] << " ";

  std::cout << std::endl;
  #endif

  delete[] results;
}

__global__ void processGPU(GPUContext ctx)
{
  int idx = blockIdx.x * blockDim.x + threadIdx.x;
  if (idx < ctx.results_sz)
  {
    ctx.results[idx] = 0x80; // for self-test

    uint32_t* tables_index = ctx.tables_indexes + idx*TABLES_COUNT;

    uint8_t* tables[TABLES_COUNT];

    tables[0] = ctx.tables + tables_index[0]*SET_SIZE*SET_SIZE;
    tables[1] = ctx.tables + tables_index[1]*SET_SIZE*SET_SIZE;
    #if TABLES_COUNT > 2
    tables[2] = ctx.tables + tables_index[2]*SET_SIZE*SET_SIZE;
    #endif
    #if TABLES_COUNT > 3
    tables[3] = ctx.tables + tables_index[3]*SET_SIZE*SET_SIZE;
    #endif
    #if TABLES_COUNT > 4
    tables[4] = ctx.tables + tables_index[4]*SET_SIZE*SET_SIZE;
    #endif

    #if TABLES_COUNT < 5
    for (uint8_t r=0; r<TABLES_COUNT; r++)
    {
      for (uint8_t s=0; s<TABLES_COUNT; s++)
      {
        for (uint8_t i=0; i<TABLES_COUNT; i++)
        {
          for (uint8_t j=0; j<TABLES_COUNT; j++)
          {
            if (
              #if TABLES_COUNT > 3
              (
                r != s && r != i && r != j &&
                s != i && s != j &&
                i != j
              )
              #elif TABLES_COUNT > 2
              (
                (r == s && r != i && r != j && i != j) ||
                (r == i && r != s && r != j && s != j) ||
                (r == j && r != s && r != i && s != i) ||
                (s == i && s != r && s != j && r != j) ||
                (s == j && s != r && s != i && r != i) ||
                (i == j && r != i && s != i && r != s)
              )
              #else
              !(r == s && s == i && i == j)
              #endif
            )
              if (!check_relation_gpu(SET_SIZE, tables[r], tables[s], tables[i], tables[j]))
                return;
          }
        }
      }
    }
    #else
    for (uint8_t r = 0; r < TABLES_COUNT; ++r)
      for (uint8_t s = 0; s < TABLES_COUNT; ++s)
        if (s != r)
          for (uint8_t i = 0; i < TABLES_COUNT; ++i)
            if (i != r && i != s)
              for (uint8_t j = 0; j < TABLES_COUNT; ++j)
                if (j != r && j != s && j != i)
                  if (!check_relation_gpu(SET_SIZE, tables[r], tables[s], tables[i], tables[j]))
                    return;
    #endif

    ctx.results[idx] |= 0x01;
  }
}

void launchGPUCalc(size_t tables_indexes_sz)
{
  // load tables indexes to GPU memory
  uint32_t* gpu_tables_indexes;
  const size_t tables_indexes_bytes_sz = tables_indexes_sz*sizeof(gpu_tables_indexes[0]);
  cudaMalloc(&gpu_tables_indexes, tables_indexes_bytes_sz);
  cudaMemcpy(gpu_tables_indexes, thread_tables_indexes, tables_indexes_bytes_sz, cudaMemcpyHostToDevice);
  gpu_context.tables_indexes = gpu_tables_indexes;
  gpu_context.tables_indexes_sz = tables_indexes_sz;

  #if SET_SIZE < 3
  std::cout << "check indexes" << std::endl;
  for (size_t i=0; i<tables_indexes_bytes_sz;)
  {
    std::cout << (uint16_t)*((uint8_t*)thread_tables_indexes + i);
    if (i%(TABLES_COUNT*sizeof(thread_tables_indexes[0])))
      std::cout << " ";
  
    i+=sizeof(thread_tables_indexes[0]);
  }

  std::cout << std::endl;
  #endif

  uint8_t* results;
  const size_t results_bytes_sz = tables_indexes_sz/TABLES_COUNT;
  cudaMalloc(&results, results_bytes_sz);
  cudaMemset(results, 0xab, results_bytes_sz);
  gpu_context.results = results;
  gpu_context.results_sz = results_bytes_sz/*/sizeof(uint32_t)*/;

  dim3 blockDim(256, 1, 1); // 256 потоков в блоке
  dim3 gridDim((GPU_TASKS_COUNT + blockDim.x - 1) / blockDim.x, 1, 1); // 114688 блоков

  // std::cout << "launch GPU core" << std::endl;

  processGPU<<<gridDim, blockDim>>>(gpu_context);

  // std::cout << "handle GPU results" << std::endl;
  handleGPUResults();

  // std::cout << "free CUDA memory" << std::endl;
  cudaFree(gpu_context.tables_indexes);
  cudaFree(gpu_context.results);

  // std::cout << "exit thread" << std::endl;
}

void createGPUThread(size_t tables_indexes_sz)
{
  // std::cout << "launch GPU calculus" << std::endl;
  gpu_thread = std::thread(launchGPUCalc, tables_indexes_sz);
}

void waitGPUThread()
{
  if (gpu_thread.joinable())
  {
    gpu_thread.join();
  }
}

int main(int argc, char** argv)
{
  std::cout << "read tables from file " << tablesFile<SET_SIZE, TABLES_COUNT-1>() << std::endl;
  all_tables = load_array<uint8_t, SET_SIZE, SET_SIZE>(tablesFile<SET_SIZE, TABLES_COUNT-1>());

  std::cout << "tables loaded, tables size = " << all_tables.size() << std::endl;

  std::cout << "load tables to GPU" << std::endl;
  uint8_t* gpu_tables;
  gpu_context.tables_sz = loadTablesToGPU(SET_SIZE, all_tables, &gpu_tables);
  gpu_context.tables = gpu_tables;

  std::cout << "tables loaded to GPU" << std::endl;

  uint32_t* tables_indexes = new uint32_t[TABLES_INDEXES_SZ];
  uint32_t* tables_index = tables_indexes;

  const auto tables_sz = all_tables.size();
  for (size_t i = 0; i < tables_sz; ++i)
  {
    for (size_t j = i+1; j < tables_sz; ++j)
    {
      #if SET_SIZE > 4
      std::cout << "j=" << j << std::endl;
      #endif
      #if TABLES_COUNT > 2
      for (size_t k = j+1; k < tables_sz; ++k)
      {
      #endif
        #if TABLES_COUNT > 3
        for (size_t l = k+1; l < tables_sz; ++l)
        {
        #endif
          #if TABLES_COUNT > 4
          for (size_t m = l+1; m < tables_sz; ++m)
          {
          #endif
            tables_index[0] = i;
            tables_index[1] = j;
            #if TABLES_COUNT > 2
            tables_index[2] = k;
            #endif
            #if TABLES_COUNT > 3
            tables_index[3] = l;
            #endif
            #if TABLES_COUNT > 4
            tables_index[4] = m;
            #endif
            tables_index += TABLES_COUNT;

            if ((tables_index - tables_indexes) >= TABLES_INDEXES_SZ)
            {
              assert((tables_index - tables_indexes) == (TABLES_INDEXES_SZ));

              waitGPUThread();
              std::memcpy(thread_tables_indexes, tables_indexes, TABLES_INDEXES_SZ*sizeof(thread_tables_indexes[0]));
              std::cout << "i=" << i << ", j=" << j
              #if TABLES_COUNT > 2
                        << ", k=" << k
              #endif
              #if TABLES_COUNT > 3
                        << ", l=" << l
              #endif
              #if TABLES_COUNT > 4
                        << ", m=" << m
              #endif
                        << ", tables indexes: " << TABLES_INDEXES_SZ
                        << ", semigroups found: " << total_semigroups_count
                        << std::endl;

              // createGPUThread(TABLES_INDEXES_SZ);
              createGPUThread((tables_index - tables_indexes));
              tables_index = tables_indexes;
            }
          #if TABLES_COUNT > 4
          }
          #endif
        #if TABLES_COUNT > 3
        }
        #endif
      #if TABLES_COUNT > 2
      }
      #endif
    }
  }

  if (tables_index > tables_indexes)
  {
    waitGPUThread();
    const size_t sz = (tables_index - tables_indexes);
    std::cout << "tables_index - tables_indexes = " << tables_index - tables_indexes << ", sz=" << sz << ", bytes=" << sz*sizeof(thread_tables_indexes[0]) << std::endl;
    std::memcpy(thread_tables_indexes, tables_indexes, sz*sizeof(thread_tables_indexes[0]));
    createGPUThread(sz);
  }

  waitGPUThread();

  freeGPUTables();
  delete[] tables_indexes;

  std::cout << "total " << TABLES_COUNT << "-strict semigroups found: " << total_semigroups_count
#if SET_SIZE < 5
  << ", semigroup set size=" << semigroups_found.size()
#endif
  << std::endl;

  std::cout << "rest tables count: " << rest_tables.size() << std::endl;

  std::vector<TableType<SET_SIZE>::type> vect(rest_tables.begin(), rest_tables.end());
  save_array(vect, tablesUnsortedFile<SET_SIZE, TABLES_COUNT>());

  #if SET_SIZE < 4
  for (auto& g : semigroups_found)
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
  #endif
    

  #if SET_SIZE < 5
  save_set(semigroups_found, semigroupsSetFile<SET_SIZE, TABLES_COUNT>());
  #endif
}
