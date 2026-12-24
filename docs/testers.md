# Test record

Apple may ask who tested the app and what changed because of it. Write down only what really happened, on the day it happened. No names or contact details here: this repo is public.

Testing so far is in-house: automated tests, and an AI assistant that goes through a picture of every screen. Nobody outside has tested the app, and it hasn't run on a real iPhone yet (December 24, 2026). Real iPhones start with TestFlight, which needs the Apple developer membership.

| Date | Version | Tested by | On | What was wrong | What changed |
| --- | --- | --- | --- | --- | --- |
| Dec 24, 2026 | 1.0, in development | Automated tests, AI screen review | iPhone 17 simulator, iOS 26.2 | At the largest text size the price page didn't fit | New layout for large text on that page |
| Dec 24, 2026 | 1.0, in development | AI screen review | iPhone 17 simulator, iOS 26.2 | The Man and Woman choice was unreadable, and the keyboard was dark on a white page | Light choice and light keyboard |
| Dec 24, 2026 | 1.0, in development | AI review of the code | none | With the Clear and Tinted Home Screen looks, iOS would have painted the photos in the widget white | Photos are marked to keep their colors, with a test for it |
| Dec 24, 2026 | 1.0, in development | Second AI check, translating back to English | none | 14 weak or wrong phrases in Spanish, Portuguese and Japanese | All 14 rewritten. A fluent reader still has to check the payment text |
