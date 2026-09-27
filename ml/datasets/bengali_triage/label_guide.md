# Label Guide — Bengali Triage Dataset

## How to label new examples

### EMERGENCY — Call ambulance immediately
Keywords: অজ্ঞান, শ্বাস নিতে পারছে না, প্রচুর রক্ত, বিষ,
         খিঁচুনি, স্ট্রোক, হার্ট অ্যাটাক, নীল হয়ে যাচ্ছে
Rule: If patient could die in the next 30 minutes → emergency

### URGENT — See doctor within hours
Keywords: ৩+ দিন জ্বর, প্রচণ্ড ব্যথা, ডেঙ্গু লক্ষণ,
         শিশুর জ্বর, রক্ত প্রস্রাবে, শ্বাসকষ্ট
Rule: Needs professional care today but not ambulance → urgent

### ROUTINE — Book appointment this week
Keywords: দীর্ঘদিন সমস্যা, চেকআপ, ওষুধ পরিবর্তন, নিয়মিত
Rule: Ongoing issue that needs professional attention → routine

### SELF_CARE — Rest and home remedies
Keywords: সাধারণ সর্দি, হালকা ব্যথা, ক্লান্তি, ছোট কাটা
Rule: Common ailment that resolves without doctor → self_care

### INSUFFICIENT — Not enough information
Keywords: ভালো লাগছে না, কিছু হচ্ছে, অসুস্থ (no details)
Rule: Cannot triage safely without more information → insufficient

## Quality Rules
1. One label per example only
2. When in doubt between emergency/urgent → choose emergency
3. When in doubt between routine/self_care → choose routine
4. NEVER assign self_care to symptoms that could be serious
5. Add source: synthetic for all team-created examples
