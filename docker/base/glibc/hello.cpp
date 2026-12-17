#include <iostream>
#include <map>
#include <stdexcept>
#include <string>
#include <vector>

int main() {
    std::vector<int> v{3, 1, 2};
    std::map<std::string, int> m{{"a", 1}, {"b", 2}};
    try {
        if (v.at(1) == 1) {
            throw std::runtime_error("boom");
        }
    } catch (const std::exception& e) {
        std::cout << e.what() << ' ' << m["b"] << std::endl;
    }
    return 0;
}
