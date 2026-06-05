#include <iostream>
#include <cstring>
#include <thread>
#include <set>
#include <chrono>
#include <cassert>
#include <cuda_runtime.h>
#include "defs.h"
#include "relation.h"
#include "../common/array_dat.h"
#include "../common/set_dat.h"
#include "../common/set_bin_io.hpp"
#include "../common/set_of_sets_bin_io.hpp"
#include "../common/array_bin_io.hpp"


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
static std::set<uint32_t> in_tables_indexes_set;
static std::set<uint32_t> out_tables_indexes_set;
static std::vector<std::array<uint32_t, TABLES_COUNT>> in_semigroups_indexes_set;
static std::vector<std::array<uint32_t, TABLES_COUNT>> out_semigroups_indexes_set;
static uint64_t total_semigroups_count;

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
      for (size_t j=i*TABLES_COUNT; j<(i*TABLES_COUNT + TABLES_COUNT); j++)
      {
        out_tables_indexes_set.insert(thread_tables_indexes[j]);
      }

      #if SET_SIZE < 5 || true
      out_semigroups_indexes_set.push_back({
          thread_tables_indexes[i*TABLES_COUNT+0],
          thread_tables_indexes[i*TABLES_COUNT+1]
        #if TABLES_COUNT > 2
        , thread_tables_indexes[i*TABLES_COUNT+2]
        #endif
        #if TABLES_COUNT > 3
        , thread_tables_indexes[i*TABLES_COUNT+3]
        #endif
        #if TABLES_COUNT > 4
        , thread_tables_indexes[i*TABLES_COUNT+4]
        #endif
        #if TABLES_COUNT > 5
        #error Not defined!
        #endif
      });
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
  auto start_thread = std::chrono::high_resolution_clock::now();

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
  gpu_context.results_sz = results_bytes_sz;

  dim3 blockDim(256, 1, 1); // 256 потоков в блоке
  dim3 gridDim((GPU_TASKS_COUNT + blockDim.x - 1) / blockDim.x, 1, 1); // 114688 блоков

  processGPU<<<gridDim, blockDim>>>(gpu_context);

  handleGPUResults();

  cudaFree(gpu_context.tables_indexes);
  cudaFree(gpu_context.results);

  auto end_thread = std::chrono::high_resolution_clock::now();
  auto thread_duration = std::chrono::duration_cast<std::chrono::microseconds>(end_thread - start_thread);
  std::cout << "GPU Thread duration: " << thread_duration.count() / 1000 << "ms" << std::endl;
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

inline auto generate_subsets(const std::vector<uint32_t>& elements)
{
  std::vector<std::set<uint32_t>> result;
  size_t N = elements.size();
  for (size_t skip = 0; skip < N; ++skip)
  {
    std::set<uint32_t> subset;
    for (size_t i = 0; i < N; ++i)
      if (i != skip)
        subset.insert(elements[i]);

    result.push_back(std::move(subset));
  }

  return result;
}

// Основная функция
template<class T, typename... Args>
inline bool all_subsets_in_semigroups(const T& semigroups_set, Args... args)
{
  static_assert((std::is_same_v<uint32_t, Args> && ...), "Args must be uint32_t");
  constexpr size_t N = sizeof...(Args);
  static_assert(N == TABLES_COUNT);

  if (N <= 1)
    return false; // Нет подмножеств размера N-1

  std::vector<uint32_t> elements = {args...};
  auto subsets = generate_subsets(elements);

  for (const auto& subset : subsets)
    if (semigroups_set.find(subset) == semigroups_set.end())
      return false;

  return true;
}

int main(int argc, char** argv)
{
  std::cout << "read tables from file " << tablesFile<SET_SIZE, 1>() << std::endl;
  // all_tables = load_array<uint8_t, SET_SIZE, SET_SIZE>(tablesFile<SET_SIZE, TABLES_COUNT-1>());
  all_tables = load_array<uint8_t, SET_SIZE, SET_SIZE>(tablesFile<SET_SIZE, 1>());

  std::cout << "tables loaded, tables size = " << all_tables.size() << std::endl;

  std::cout << "load tables to GPU" << std::endl;
  uint8_t* gpu_tables;
  gpu_context.tables_sz = loadTablesToGPU(SET_SIZE, all_tables, &gpu_tables);
  gpu_context.tables = gpu_tables;

  std::cout << "tables loaded to GPU" << std::endl;

  #if TABLES_COUNT > 2
  std::cout << "read tables indexes from file " << tablesIndexesFile<SET_SIZE, TABLES_COUNT-1>() << std::endl;
  read_set_of_numbers_bin(in_tables_indexes_set, tablesIndexesFile<SET_SIZE, TABLES_COUNT-1>());

  auto in_file = semigroupsIndexesFile<SET_SIZE, TABLES_COUNT-1>();
  std::cout << "read semigroups indexes from file " << in_file << std::endl;
  in_semigroups_indexes_set = read_vector_of_arrays<TABLES_COUNT>(in_file);
  #else
  for (size_t i=0; i<all_tables.size(); ++i)
    in_tables_indexes_set.insert(i);
  #endif

  uint32_t* tables_indexes = new uint32_t[TABLES_INDEXES_SZ];
  uint32_t* tables_index = tables_indexes;
  uint64_t skipped = 0;

  const auto tables_sz = in_tables_indexes_set.size();
  std::vector<uint32_t> in_tables_indexes_vector(in_tables_indexes_set.begin(), in_tables_indexes_set.end());
  auto start_collecting = std::chrono::high_resolution_clock::now();
  for (size_t i = 0; i < tables_sz; ++i)
  {
    for (size_t j = i+1; j < tables_sz; ++j)
    {
      #if SET_SIZE > 4 && TABLES_COUNT > 4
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

            #if 0 && TABLES_COUNT > 2
            if (!all_subsets_in_semigroups(
              in_semigroups_indexes_set,
              in_tables_indexes_vector[i], in_tables_indexes_vector[j], in_tables_indexes_vector[k]
              #if TABLES_COUNT > 3
              , in_tables_indexes_vector[l]
              #endif
              #if TABLES_COUNT > 4
              , in_tables_indexes_vector[m]
              #endif
            ))
            {
              #if 0
              std::cout << "skip " << "i=" << in_tables_indexes_vector[i] << ", j=" << in_tables_indexes_vector[j] << ", k=" << in_tables_indexes_vector[k]
              #if TABLES_COUNT > 3
              << ", l=" << in_tables_indexes_vector[l]
              #endif
              #if TABLES_COUNT > 4
              << ", m=" << in_tables_indexes_vector[m]
              #endif
              << std::endl;
              ;
              #endif
              // skipped++;
              continue;
            }
            #endif

            tables_index[0] = in_tables_indexes_vector[i];
            tables_index[1] = in_tables_indexes_vector[j];
            #if TABLES_COUNT > 2
            tables_index[2] = in_tables_indexes_vector[k];
            #endif
            #if TABLES_COUNT > 3
            tables_index[3] = in_tables_indexes_vector[l];
            #endif
            #if TABLES_COUNT > 4
            tables_index[4] = in_tables_indexes_vector[m];
            #endif
            tables_index += TABLES_COUNT;

            if ((tables_index - tables_indexes) >= TABLES_INDEXES_SZ)
            {
              assert((tables_index - tables_indexes) == (TABLES_INDEXES_SZ));

              auto end_collecting = std::chrono::high_resolution_clock::now();
              auto collecting_duration = std::chrono::duration_cast<std::chrono::microseconds>(end_collecting - start_collecting);
              std::cout << "Collecting time: " << collecting_duration.count() / 1000 << "ms" << std::endl;

              auto start_wait_thread = std::chrono::high_resolution_clock::now();
              waitGPUThread();
              auto end_wait_thread = std::chrono::high_resolution_clock::now();
              auto wait_thread_duration = std::chrono::duration_cast<std::chrono::microseconds>(end_wait_thread - start_wait_thread);
              std::cout << "Wait GPU thread time: " << wait_thread_duration.count() / 1000 << "ms" << std::endl;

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
                        << ", skipped: " << skipped
                        << ", semigroups found: " << total_semigroups_count
                        << std::endl;

              // createGPUThread(TABLES_INDEXES_SZ);
              createGPUThread((tables_index - tables_indexes));
              tables_index = tables_indexes;
              start_collecting = std::chrono::high_resolution_clock::now();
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
    std::cout << "tables_index - tables_indexes = "
              << tables_index - tables_indexes
              << ", sz=" << sz
              << ", bytes="
              << sz*sizeof(thread_tables_indexes[0])
              << ", skipped: " << skipped
              << std::endl;
    std::memcpy(thread_tables_indexes, tables_indexes, sz*sizeof(thread_tables_indexes[0]));
    createGPUThread(sz);
  }

  waitGPUThread();

  freeGPUTables();
  delete[] tables_indexes;

  std::cout << "total " << TABLES_COUNT << "-strict semigroups found: " << total_semigroups_count
#if SET_SIZE < 5 || true
  << ", semigroup set size=" << out_semigroups_indexes_set.size()
#endif
  << std::endl;

  std::cout << "rest tables count: " << out_tables_indexes_set.size() << std::endl;

  //std::vector<TableType<SET_SIZE>::type> vect(rest_tables.begin(), rest_tables.end());
  //save_array(vect, tablesUnsortedFile<SET_SIZE, TABLES_COUNT>());
  auto out_file = tablesIndexesFile<SET_SIZE, TABLES_COUNT>();
  std::cout << "save set of tables indexes to the file: " << out_file << std::endl;
  write_set_of_numbers_bin(out_tables_indexes_set, out_file);

  #if SET_SIZE < 4
  for (auto& g : out_semigroups_indexes_set)
  {
    std::cout << "---" << std::endl;
    for (auto& t : g)
    {
      const auto& table = all_tables[t];
      for (auto& row : table)
      {
        for (auto v : row)
          std::cout << (uint16_t)v;

        std::cout << std::endl;
      }

      std::cout << std::endl;
    }
  }
  #endif

  #if SET_SIZE < 5 || true
  out_file = semigroupsIndexesFile<SET_SIZE, TABLES_COUNT>();
  std::cout << "save out semigrous set to file: " << out_file << std::endl;
  write_vector_of_arrays(out_semigroups_indexes_set, out_file);
  #endif
}
