"""Opt-in XML reader for small documents that do not require a DTD."""

import sys
import xml.etree.ElementTree as ET
import xml.parsers.expat as expat
from typing import BinaryIO

LIMIT = 4 * 1024 * 1024


class ForbiddenXML(ValueError):
    """The document violates the size or DTD policy."""


def _reject_doctype(*_args):
    # Expat calls this before processing any internal subset (CVE-2026-137992).
    raise ForbiddenXML("XML document types are disabled")


def read_xml(stream: BinaryIO) -> ET.Element:
    """Read one complete XML document from a blocking binary stream."""
    data = bytearray()
    while True:
        chunk = stream.read(min(65536, LIMIT + 1 - len(data)))
        if not isinstance(chunk, bytes):
            raise TypeError("expected a blocking binary stream")
        if not chunk:
            break
        if len(data) + len(chunk) > LIMIT:
            raise ForbiddenXML("XML exceeds 4 MiB")
        data.extend(chunk)

    # ElementTree's pure-Python fallback can miss bare doctypes. Check once
    # with Expat directly, then parse only the same immutable bytes.
    document = bytes(data)
    parser = expat.ParserCreate()
    parser.StartDoctypeDeclHandler = _reject_doctype
    parser.SetParamEntityParsing(expat.XML_PARAM_ENTITY_PARSING_NEVER)
    try:
        parser.Parse(document, True)
    except expat.ExpatError as exc:
        raise ET.ParseError(str(exc)) from exc
    return ET.fromstring(document)


if __name__ == "__main__":
    try:
        read_xml(sys.stdin.buffer)
    except (ET.ParseError, LookupError, ValueError):
        sys.exit("Rejected XML document")
    print("XML accepted")
