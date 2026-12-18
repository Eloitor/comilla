#include "Beam.h"
#include <cassert>
#include <vector>

// With just a blank and one letter, enumerate every valid alignment.
int main() {
    float x = std::log(0.5f);
    std::vector<float> ctc(3 * 4, lip::impossible);
    for (int i = 0; i < 3; ++i) ctc[4 * i] = ctc[4 * i + 2] = x;
    lip::Search search{ctc.data(), 3, 4};
    auto empty = search.start();
    auto a = search.extend(empty, 0, 2, 0);
    auto aa = search.extend(a, 0, 2, 0);
    auto check = [](float score, float probability) {
        assert(std::abs(std::exp(score / 0.1f) - probability) < 1e-5f);
    };
    check(a.score, 7.f / 8);
    check(search.finish(empty, 0), 1.f / 8);
    check(search.finish(a, 0), 6.f / 8);
    check(search.finish(aa, 0), 1.f / 8);
    check(search.extend(aa, 0, 2, 0).score, 0);

    // Two distinct symbols separated by a blank.
    std::vector<float> clear(3 * 5, lip::impossible);
    clear[2] = clear[5] = clear[13] = 0;
    lip::Search phrase{clear.data(), 3, 5};
    assert(phrase.match({{3, 2}, {2, 3}}) == 1);
    assert(phrase.match({{3, 2}, {3, 3}}) == -1);
    assert(phrase.match({{2, 3, 2, 3}, {}}) == -1);
    clear[12] = -0.01;
    assert(phrase.match({{2, 2}, {2, 3}}) == -1);
}
