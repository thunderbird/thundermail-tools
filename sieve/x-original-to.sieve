require ["envelope", "envelope-dsn", "editheader", "variables"];

# Remove any header that the sender wrote. A sender can forge it.
deleteheader :is "X-Original-To";

# Copy the original recipient into the header. Remove the address type
# (rfc822;) when it is present. The match is not case sensitive.
if envelope :matches "orcpt" "rfc822;*" {
    addheader :last "X-Original-To" "${1}";
} elsif envelope :matches "orcpt" "*" {
    addheader :last "X-Original-To" "${1}";
# An alias has no original recipient. Use the envelope recipient.
} elsif envelope :matches "to" "*" {
    addheader :last "X-Original-To" "${1}";
}
