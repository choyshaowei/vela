# Third-party notices

Vela has no third-party code dependencies.

## Stats

The temperature sensor names for every chip except the M3 Max and M3 Ultra come from
[Stats](https://github.com/exelban/stats) by Serhiy Mytrovtsiy, file `Modules/Sensors/values.swift` at commit
`8dacd769b2e5d4c0e4cd1e69dc51f89cea6dcc9c`. They are used under this license:

```
MIT License

Copyright (c) 2019 Serhiy Mytrovtsiy

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Thanks

Thanks to [macos-smc-fan](https://github.com/agoodkind/macos-smc-fan) by Alexander Goodkind (MIT) for documenting how fan
control works on Apple silicon. Vela follows that sequence with its own code.

Thanks to [iSMC](https://github.com/dkorunic/iSMC) (GPL-3.0) for its public documentation of Apple's sensors. Vela
contains no code or tables from it.
