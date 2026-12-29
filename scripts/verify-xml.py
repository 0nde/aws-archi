"""Exercise the image's opt-in reader and its normal XML runtime."""

import io
import unittest
import xml.etree.ElementTree as ET

from aws_archi_xml import ForbiddenXML, read_xml


class ShortReads(io.BytesIO):
    def read(self, size):
        return super().read(min(3, size))


class XMLTests(unittest.TestCase):
    def test_normal_document(self):
        document = '<root xmlns="urn:test" id="1">ok &amp; ok</root>'
        for encoding in ("utf-8", "utf-16"):
            root = read_xml(ShortReads(document.encode(encoding)))
            self.assertEqual(root.tag, "{urn:test}root")
            self.assertEqual(root.get("id"), "1")
            self.assertEqual(root.text, "ok & ok")

    def test_doctype_refused_before_internal_subset(self):
        for encoding in ("utf-8", "utf-16"):
            for xml in ("<!DOCTYPE root><root/>", "<!DOCTYPE root [",
                        '<!DOCTYPE root SYSTEM "urn:example"><root/>'):
                with self.subTest(encoding=encoding, xml=xml):
                    with self.assertRaises(ForbiddenXML):
                        read_xml(ShortReads(xml.encode(encoding)))
        # Ordinary Python clients retain their original DTD handling.
        self.assertEqual(ET.fromstring("<!DOCTYPE root><root/>").tag, "root")

    def test_size_limit(self):
        data = b"<root/>".ljust(4 * 1024 * 1024)
        self.assertEqual(read_xml(io.BytesIO(data)).tag, "root")
        with self.assertRaises(ForbiddenXML):
            read_xml(io.BytesIO(data + b" "))

    def test_incomplete_or_trailing_input(self):
        for data in (b"<root>", b"<root/><extra/>"):
            with self.assertRaises(ET.ParseError):
                read_xml(ShortReads(data))
        with self.assertRaises(TypeError):
            read_xml(io.StringIO("<root/>"))


if __name__ == "__main__":
    unittest.main()
