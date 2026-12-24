#pragma once

namespace scrolling {

template <class Page>
class Hold {
 public:
  explicit Hold(Page& page) : page_(page) {}

  bool Waits() const { return waits_; }
  float Goal() const { return waits_ ? goal_ : page_.Top(); }

  void To(float where) {
    bool waited = waits_;
    waits_ = true;
    where = page_.SetBar(where);
    if (waited) return;
    goal_ = where;
    page_.Look();
    Arrive();
  }

  void Arrive() {
    if (!waits_ || !page_.Ready()) return;
    float latest = page_.Bar(goal_);
    waits_ = false;
    page_.Move(goal_);
    if (latest != goal_) return To(latest);
    page_.Look();
  }

  void Shift(float by) {
    if (waits_) goal_ += by;
  }

 private:
  Page& page_;
  bool waits_ = false;
  float goal_ = 0;
};

}
