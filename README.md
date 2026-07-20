# Установка инструментов
Все выполнялось на Linux Mint 22.3, c++ 13.3.0, nvcc 13.3.33.

Создать рабочую папку:
```sh
mkdir build
cd build
```
Далее все команды запускать из этой папки.

Установка компилятора nvcc:
```sh
wget https://developer.download.nvidia.com/compute/cuda/repos/ubuntu2404/x86_64/cuda-keyring_1.1-1_all.deb
sudo dpkg -i cuda-keyring_1.1-1_all.deb
sudo apt update
sudo apt install -y cuda-toolkit
echo 'export PATH=/usr/local/cuda/bin:$PATH' >> ~/.bashrc
echo 'export LD_LIBRARY_PATH=/usr/local/cuda/lib64:$LD_LIBRARY_PATH' >> ~/.bashrc
source ~/.bashrc
```

# Исходные таблицы Кэли
Скомпилировать утилиту для генерации таблиц Кэли:
```sh
g++ ../tables/main.cpp -o tables
```

Сгенерировать таблицы Кэли ассоциативных операций:
```sh
./tables
```

На выходе получится список файлов таблиц:
```
tables_2x1.dat
tables_3x1.dat
tables_4x1.dat
tables_5x1.dat
```

Эти файлы содержат отсортированные списки таблиц Кэли полугрупп, которые используются утилитами для вычисления кратных полугрупп.

# Множество из 2 элементов
Компилируем утилиту для генерации 2-кратных полугрупп:
```sh
nvcc ../cuda/main.cu -o cuda_2x2 -O4 -DSET_SIZE=2 -DTABLES_COUNT=2
```

Запускаем утилиту генерации 2-кратных полугрупп:
```sh
./cuda_2x2
```

На выходе получаем 2 файла:
```
semigroups_indexes_2x2.dat
tables_indexes_2x2.dat
```
Файл `semigroups_indexes_2x2.dat` содержит множество найденых 2-кратных полугрупп, каждый элемент которых содержит индексы таблиц из того же файла. Файл `tables_indexes_2x2.dat` содержит множество индексов таблиц из файла `tables_2x1.dat`, которые присутствуют в найденых кратных полугруппах; этот файл используется для поиска (n+1)-кратных полугрупп, но в данном случае он будет содержать пустой массив, т.к. для множества из 2 элементов 2-кратных полугрупп нет.

Ниже также будет применяться файл с отсортированными кратными полугруппами. Чтобы получить такой файл, необходимо скомпилировать и запустить утилиту:
```sh
g++ ../tables/sort_semigroups.cpp -o sort_semigroups_2x2 -O4 -DSET_SIZE=2 -DTABLES_COUNT=2
./sort_semigroups_2x2
```

На выходе получится файл `semigroups_sorted_indexes_2x2.dat`. В данном случае он не нужен, но для множеств большей мощности этот файл будет нужен.

# Множество из 3 элементов
## 2-кратные полугруппы
Компилируем утилиты:
```sh
nvcc ../cuda/main.cu -o cuda_3x2 -O4 -DSET_SIZE=3 -DTABLES_COUNT=2
g++ ../tables/sort_semigroups.cpp -o sort_semigroups_3x2 -O4 -DSET_SIZE=3 -DTABLES_COUNT=2
```

Запускаем утилиты:
```sh
./cuda_3x2
./sort_semigroups_3x2
```

Файлы на выходе:
```
tables_indexes_3x2.dat
semigroups_indexes_3x2.dat
semigroups_sorted_indexes_3x2.dat
```

## 3-кратные полугруппы
Компилируем утилиты:
```sh
nvcc ../cuda/main.cu -o cuda_3x3 -O4 -DSET_SIZE=3 -DTABLES_COUNT=3
g++ ../tables/sort_semigroups.cpp -o sort_semigroups_3x3 -O4 -DSET_SIZE=3 -DTABLES_COUNT=3
```

Запускаем утилиты:
```sh
./cuda_3x3
./sort_semigroups_3x3
```

Файлы на выходе:
```
tables_indexes_3x3.dat
semigroups_indexes_3x3.dat
semigroups_sorted_indexes_3x3.dat
```

Как можно видеть, 3-кратных полугрупп с попарно различными операциями на 3-элементном множестве не существует.

# Множество из 4 элементов
## 2-кратные полугруппы
Компилируем утилиты:
```sh
nvcc ../cuda/main.cu -o cuda_4x2 -O4 -DSET_SIZE=4 -DTABLES_COUNT=2
g++ ../tables/sort_semigroups.cpp -o sort_semigroups_4x2 -O4 -DSET_SIZE=4 -DTABLES_COUNT=2
```

Запускаем утилиты:
```sh
./cuda_4x3
./sort_semigroups_4x2
```

Файлы на выходе:
```
tables_indexes_4x2.dat
semigroups_indexes_4x2.dat
semigroups_sorted_indexes_4x2.dat
```

## 3-кратные полугруппы
Компилируем утилиты:
```sh
nvcc ../cuda/main.cu -o cuda_4x3 -O4 -DSET_SIZE=4 -DTABLES_COUNT=3
g++ ../tables/sort_semigroups.cpp -o sort_semigroups_4x3 -O4 -DSET_SIZE=4 -DTABLES_COUNT=3
```

Запускаем утилиты:
```sh
./cuda_4x3
./sort_semigroups_4x3
```

Файлы на выходе:
```
tables_indexes_4x3.dat
semigroups_indexes_4x3.dat
semigroups_sorted_indexes_4x3.dat
```

Также нужно проверить, что 2-элементные подмножества операций, полученные из каждой вычисленной 3-кортежной полугруппы, также является 2-кортежной полугруппой. Для этого сначала скомпилируем утилиту, которая генерирует 2-кортежные полугруппы из полученных 3-кортежных полугрупп.
```sh
g++ ../tables/n_minus_1_subsets.cpp -o n_minus_1_subsets_4x3 -O4 -DSET_SIZE=4 -DTABLES_COUNT=3
```
После чего запускаем утилиту:
```sh
./n_minus_1_subsets_4x3
```
На выходе получится файл `subsets_indexes_4x2.dat`, который содержит пары индексов таблиц Кэли, которые нужно проверить на то, что они являются 2-кратными полугруппами. Для этого достаточно проверить, что каждая такая пара из этого файла содержится в файле `semigroups_sorted_indexes_4x2.dat`. Скомпилируем и запустим утилиту для этого:
```sh
g++ ../tables/check_n_minus_1_subsets.cpp -o check_n_minus_1_subsets_4x2 -O4 -DSET_SIZE=4 -DTABLES_COUNT=2
./check_n_minus_1_subsets_4x2
```

Т. о. можно убедиться, что каждая пара операций является 2-кратной подгруппой.

## 4-кратные полугруппы
Компилируем утилиты:
```sh
nvcc ../cuda/main.cu -o cuda_4x4 -O4 -DSET_SIZE=4 -DTABLES_COUNT=4
g++ ../tables/sort_semigroups.cpp -o sort_semigroups_4x4 -O4 -DSET_SIZE=4 -DTABLES_COUNT=4
g++ ../tables/n_minus_1_subsets.cpp -o n_minus_1_subsets_4x4 -O4 -DSET_SIZE=4 -DTABLES_COUNT=4
g++ ../tables/check_n_minus_1_subsets.cpp -o check_n_minus_1_subsets_4x3 -O4 -DSET_SIZE=4 -DTABLES_COUNT=3
```

Запускаем утилиты:
```sh
./cuda_4x4
./sort_semigroups_4x4
./n_minus_1_subsets_4x4
./check_n_minus_1_subsets_4x3
```

Файлы на выходе:
```
tables_indexes_4x4.dat
semigroups_indexes_4x4.dat
semigroups_sorted_indexes_4x4.dat
subsets_indexes_4x3.dat
```

## 5-кратные полугруппы
Компилируем утилиты:
```sh
nvcc ../cuda/main.cu -o cuda_4x5 -O4 -DSET_SIZE=4 -DTABLES_COUNT=5
g++ ../tables/sort_semigroups.cpp -o sort_semigroups_4x5 -O4 -DSET_SIZE=4 -DTABLES_COUNT=5
g++ ../tables/n_minus_1_subsets.cpp -o n_minus_1_subsets_4x5 -O4 -DSET_SIZE=4 -DTABLES_COUNT=5
g++ ../tables/check_n_minus_1_subsets.cpp -o check_n_minus_1_subsets_4x4 -O4 -DSET_SIZE=4 -DTABLES_COUNT=4
```

Запускаем утилиты:
```sh
./cuda_4x5
./sort_semigroups_4x5
./n_minus_1_subsets_4x5
./check_n_minus_1_subsets_4x4
```

Файлы на выходе:
```
tables_indexes_4x5.dat
semigroups_indexes_4x5.dat
semigroups_sorted_indexes_4x5.dat
subsets_indexes_4x4.dat
```

# Множество из 5 элементов
## 2-кратные полугруппы
Компилируем утилиты:
```sh
nvcc ../cuda/main.cu -o cuda_5x2 -O4 -DSET_SIZE=5 -DTABLES_COUNT=2
g++ ../tables/sort_semigroups.cpp -o sort_semigroups_5x2 -O4 -DSET_SIZE=5 -DTABLES_COUNT=2
```

Запускаем утилиты:
```sh
./cuda_5x2
./sort_semigroups_5x2
```

Файлы на выходе:
```
tables_indexes_5x2.dat
semigroups_indexes_5x2.dat
semigroups_sorted_indexes_5x2.dat
```

## 3-кратные полугруппы
Компилируем утилиты:
```sh
nvcc ../cuda/main.cu -o cuda_5x3 -O4 -DSET_SIZE=5 -DTABLES_COUNT=3
g++ ../tables/sort_semigroups.cpp -o sort_semigroups_5x3 -O4 -DSET_SIZE=5 -DTABLES_COUNT=3
g++ ../tables/n_minus_1_subsets.cpp -o n_minus_1_subsets_5x3 -O4 -DSET_SIZE=5 -DTABLES_COUNT=3
g++ ../tables/check_n_minus_1_subsets.cpp -o check_n_minus_1_subsets_5x2 -O4 -DSET_SIZE=5 -DTABLES_COUNT=2
```

Запускаем утилиты:
```sh
./cuda_5x3
./sort_semigroups_5x3
./n_minus_1_subsets_5x3
./check_n_minus_1_subsets_5x2
```

Файлы на выходе:
```
tables_indexes_5x3.dat
semigroups_indexes_5x3.dat
semigroups_sorted_indexes_5x3.dat
subsets_indexes_5x2.dat
```

## 4- и 5-кратные полугруппы
Все компилируется и запускается аналогично, но выполняется все очень долго, поэтому пока эти кратные полугруппы не посчитаны.


# Дополнительные утилиты
Компиляция
```sh
g++ ../tables/calc_rest_subsets.cpp -o calc_rest_subsets_4x2 -O4 -std=c++20 -DSET_SIZE=4 -DTABLES_COUNT=2
g++ ../tables/calc_rest_subsets.cpp -o calc_rest_subsets_4x3 -O4 -std=c++20 -DSET_SIZE=4 -DTABLES_COUNT=3
g++ ../tables/calc_rest_subsets.cpp -o calc_rest_subsets_4x4 -O4 -std=c++20 -DSET_SIZE=4 -DTABLES_COUNT=4
g++ ../tables/calc_rest_subsets.cpp -o calc_rest_subsets_5x2 -O4 -std=c++20 -DSET_SIZE=5 -DTABLES_COUNT=2
g++ ../tables/calc_rest_subsets.cpp -o calc_rest_subsets_5x3 -O4 -std=c++20 -DSET_SIZE=5 -DTABLES_COUNT=3
g++ ../tables/calc_rest_subsets.cpp -o calc_rest_subsets_5x4 -O4 -std=c++20 -DSET_SIZE=5 -DTABLES_COUNT=4
```

Запуск
```sh
calc_rest_subsets_4x2
calc_rest_subsets_4x3
calc_rest_subsets_4x4
calc_rest_subsets_5x2
calc_rest_subsets_5x3
calc_rest_subsets_5x4
```

Данные утилиты загружают файлы
```
subsets_indexes_4x2.dat
subsets_indexes_4x3.dat
subsets_indexes_4x4.dat
subsets_indexes_5x2.dat
subsets_indexes_5x3.dat
subsets_indexes_5x4.dat
```
и подсчитывают число уникальных подмножеств операций меньшей мощности. Эти утилиты могут быть полезны, если нужно получить общее число таблиц Кэли для множества найденных кратных полугрупп.

# Мониторинг загрузки видеокарты
```sh
watch -n 1 nvidia-smi
```
или компактнее
```sh
watch -n 1 nvidia-smi --query-gpu=utilization.gpu,utilization.memory --format=csv
```
