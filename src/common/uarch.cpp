#include <cstdint>
#include <cstdio>
#include <cstring>

#include "global.hpp"
#include "uarch.hpp"

char* get_str_process(struct uarch* arch) {
  size_t buf_len = strlen(STRING_UNKNOWN) + 1;
  char* str = (char *) emalloc(sizeof(char) * buf_len);
  int32_t process = arch->process;

  if(process == UNK) {
    snprintf(str, buf_len, "%s", STRING_UNKNOWN);
  }
  else if(process > 100) {
    snprintf(str, buf_len, "%.2fum", (double)process/100);
  }
  else if(process > 0){
    snprintf(str, buf_len, "%dnm", process);
  }
  else {
    snprintf(str, buf_len, "%s", STRING_UNKNOWN);
    printBug("Found invalid process: '%d'", process);
  }

  return str;
}

