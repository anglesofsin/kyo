// SPDX-License-Identifier: BSD-2-Clause
//! A bounded local arithmetic evaluator for the command field. No code execution.
struct Parser<'a> {
    input: &'a [u8],
    at: usize,
    depth: usize,
}
impl Parser<'_> {
    fn skip(&mut self) {
        while self.input.get(self.at).is_some_and(u8::is_ascii_whitespace) {
            self.at += 1;
        }
    }
    fn take(&mut self, byte: u8) -> bool {
        self.skip();
        if self.input.get(self.at) == Some(&byte) {
            self.at += 1;
            true
        } else {
            false
        }
    }
    fn expression(&mut self) -> Option<f64> {
        let mut value = self.product()?;
        loop {
            if self.take(b'+') {
                value += self.product()?;
            } else if self.take(b'-') {
                value -= self.product()?;
            } else {
                break;
            }
        }
        Some(value)
    }
    fn product(&mut self) -> Option<f64> {
        let mut value = self.atom()?;
        loop {
            if self.take(b'*') {
                value *= self.atom()?;
            } else if self.take(b'/') {
                let divisor = self.atom()?;
                if divisor == 0.0 {
                    return None;
                }
                value /= divisor;
            } else if self.take(b'%') {
                let divisor = self.atom()?;
                if divisor == 0.0 {
                    return None;
                }
                value %= divisor;
            } else {
                break;
            }
        }
        Some(value)
    }
    fn atom(&mut self) -> Option<f64> {
        self.skip();
        if self.depth >= 16 {
            return None;
        }
        self.depth += 1;
        let result = if self.take(b'(') {
            let value = self.expression()?;
            if !self.take(b')') {
                return None;
            }
            value
        } else if self.take(b'-') {
            -self.atom()?
        } else if self.take(b'+') {
            self.atom()?
        } else {
            let start = self.at;
            while self
                .input
                .get(self.at)
                .is_some_and(|c| c.is_ascii_digit() || *c == b'.')
            {
                self.at += 1;
            }
            std::str::from_utf8(&self.input[start..self.at])
                .ok()?
                .parse::<f64>()
                .ok()?
        };
        self.depth -= 1;
        Some(result)
    }
}
pub fn calculate(input: &str) -> Option<String> {
    if input.len() > 256 || !input.bytes().any(|c| b"+-*/%".contains(&c)) {
        return None;
    }
    let mut parser = Parser {
        input: input.as_bytes(),
        at: 0,
        depth: 0,
    };
    let value = parser.expression()?;
    parser.skip();
    if parser.at != input.len() || !value.is_finite() {
        return None;
    }
    Some(if value == 0.0 {
        "0".into()
    } else {
        format!("{value:.10}")
            .trim_end_matches('0')
            .trim_end_matches('.')
            .into()
    })
}
#[cfg(test)]
mod tests {
    use super::calculate;
    #[test]
    fn precedence() {
        assert_eq!(calculate("2+3*4"), Some("14".into()));
    }
    #[test]
    fn parentheses() {
        assert_eq!(calculate("(2+3)*4"), Some("20".into()));
    }
    #[test]
    fn fractional() {
        assert_eq!(calculate("1/8"), Some("0.125".into()));
    }
    #[test]
    fn zero_division() {
        assert_eq!(calculate("1/0"), None);
    }
    #[test]
    fn malformed() {
        for text in ["1+alert(1)", "1++", "(2*3", "2*3;4"] {
            assert_eq!(calculate(text), None);
        }
    }
    #[test]
    fn nesting_is_bounded() {
        assert_eq!(calculate(&format!("{}1+2{}", "(".repeat(30), ")".repeat(30))), None);
    }
    #[test]
    fn no_unsigned_query_results() {
        assert_eq!(calculate("1234"), None);
    }
}
