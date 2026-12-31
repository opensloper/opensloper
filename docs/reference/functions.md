---
description: "Every function, operator and unit OpenSloper's pattern formulas can use, such as sqrt, atan2 and cm, with what each gives."
---

# Formula functions and units

!!! note

    This page is generated from the program by `opensloper-cli doc functions`; do not edit it by hand.

Formulas can use these functions. Angles are in degrees, 0° pointing right and 90° up. Function names are written in lower case and are the same in every language.

| Function | Values | What it gives |
| --- | --- | --- |
| `sin(angle)` | 1 | Sine of an angle in degrees |
| `cos(angle)` | 1 | Cosine of an angle in degrees |
| `tan(angle)` | 1 | Tangent of an angle in degrees |
| `asin(value)` | 1 | The angle, in degrees, whose sine is the value (-1 to 1) |
| `acos(value)` | 1 | The angle, in degrees, whose cosine is the value (-1 to 1) |
| `atan(value)` | 1 | The angle, in degrees from -90 to 90, whose tangent is the value |
| `atan2(dy, dx)` | 2 | The angle, in degrees, of the direction given by dy and dx, all the way round; dx may be 0 |
| `sqrt(value)` | 1 | Square root; the value cannot be negative |
| `abs(value)` | 1 | The value without its sign |
| `sign(value)` | 1 | 1 for a value above 0, -1 for one below 0, and 0 for 0 |
| `min(a, b, ...)` | 2 or more | The smallest of two or more values |
| `max(a, b, ...)` | 2 or more | The largest of two or more values |
| `sum(a, b, ...)` | 2 or more | Two or more values added together |
| `avg(a, b, ...)` | 2 or more | The average of two or more values |
| `round(value, step)` | 1 or 2 | Rounded to the nearest whole number, or to the nearest multiple of the step when one is given: round(@waist / 4, 0.5) is to the nearest half |
| `floor(value)` | 1 | Rounded down to a whole number |
| `ceil(value)` | 1 | Rounded up to a whole number |
| `mod(value, divisor)` | 2 | What is left over when the value is divided by the divisor; it has the divisor's sign, so mod(-30, 360) is 330 |
| `exp(value)` | 1 | e, about 2.718, to the power of the value |
| `ln(value)` | 1 | Natural logarithm; the value must be above 0 |
| `log10(value)` | 1 | Logarithm to base 10; the value must be above 0 |
| `bisect(angle, angle)` | 2 | The direction, in degrees, halfway between two directions, the shorter way round |
| `distance(A, B)` | 2 | How far it is from point A to point B, with no edge needed between them |
| `direction(A, B)` | 2 | Which way point B is from point A, in degrees from 0 to 360, with 90 up; the points must be in different places |

A value within 0.000001 of a whole number counts as that number, so `ceil(Front.length / 8)` is 10 for a length of 80, however the length was worked out.

## Constant

`PI`, about 3.14159, is written without brackets, in capitals or not: `@waist / (2 * PI)` is the radius of a circle as far round as the waist.

All angles are in degrees. To convert to radians, multiply by `PI / 180`.

## Operators

In order of precedence, highest first. `^` groups from the right and binds tighter than a leading minus, so `-2^2` is -4.

| Operator | Meaning |
| --- | --- |
| `( )` | Grouping |
| `^` | Power |
| `-` | Minus a value |
| `*` `/` | Multiply and divide |
| `+` `-` | Add and subtract |
| `<` `>` `<=` `>=` `==` `!=` | Compare two values: less than, more than, at most, at least, equal, not equal. Gives 1 when it holds, 0 when it does not |
| `&&` | Both hold |
| <code>&#124;&#124;</code> | Either holds, or both |
| `? :` | The first value when the condition holds, else the second |

## Conditions

`@hip > 100 ? 3 : 2` gives 3 when the hip is more than 100, and 2 when it is not.

- Only the value chosen is worked out, so `#gap == 0 ? 0 : 10 / #gap` never divides by zero.
- Conditions can follow one another: `@hip > 120 ? 4 : @hip > 100 ? 3 : 2`.
- Compare two values at a time. For a range, write `@hip > 90 && @hip < 100`, not `90 < @hip < 100`.
- Values less than 0.000001 apart are equal.
- Any number can be a condition: 0 does not hold, and anything else does.
- Put a condition in brackets to go on calculating with it: `(@hip > 100 ? 3 : 2) * 2`.

## Units

A plain number is in the pattern's unit. A number may carry a unit written straight after it, in any case, and is then converted to the pattern's unit: `400mm`, `1.5cm`, `2in`. A number written with a unit keeps its meaning in every pattern, and Convert Pattern Units leaves it alone.

| Unit | In millimetres |
| --- | --- |
| `mm` | 1 |
| `cm` | 10 |
| `in` | 25.4 |
