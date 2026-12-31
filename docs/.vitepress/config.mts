import { defineConfig } from 'vitepress'

export default defineConfig({
  lang: 'en',
  title: 'Vyn',
  description: 'Documentation for the Vyn programming language',
  base: '/docs/',
  lastUpdated: false,
  markdown: {
    languageAlias: { vyn: 'cpp' }
  },
  head: [['link', { rel: 'icon', href: '/docs/icon.svg' }]],
  themeConfig: {
    logo: '/icon.svg',
    nav: [
      { text: 'Getting Started', link: '/Getting_Started/Hello_World' },
      { text: 'Language', link: '/Language_Fundamentals/Basic_Types' },
      { text: 'Ownership', link: '/Ownership/OOP_Safety' },
      { text: 'Standard Modules', link: '/Standard_Modules/Vector' },
      { text: 'Interoperability', link: '/Interoperability/Cpp_Interoperability' }
    ],
    sidebar: [
      {
        text: 'Getting Started',
        items: [
          { text: 'Hello World', link: '/Getting_Started/Hello_World' }
        ]
      },
      {
        text: 'Language Fundamentals',
        items: [
          { text: 'Basic Types', link: '/Language_Fundamentals/Basic_Types' },
          { text: 'Variables', link: '/Language_Fundamentals/Variables' },
          { text: 'Functions', link: '/Language_Fundamentals/Functions' },
          { text: 'Statements', link: '/Language_Fundamentals/Statements' },
          { text: 'Comments', link: '/Language_Fundamentals/Comments' },
          { text: 'Modules', link: '/Language_Fundamentals/Modules' },
          { text: 'Naming', link: '/Language_Fundamentals/Naming' },
          { text: 'Enums & Namespaces', link: '/Language_Fundamentals/Enums_and_Namespaces' },
          { text: 'Structs & Classes', link: '/Language_Fundamentals/Structs_and_Classes' }
        ]
      },
      {
        text: 'Ownership & Safety',
        items: [
          { text: 'OOP Safety', link: '/Ownership/OOP_Safety' },
          { text: 'Ownership Model', link: '/Ownership/Ownership_Model' },
          { text: 'Borrowing & Lifetimes', link: '/Ownership/Borrowing_and_Lifetimes' },
          { text: 'Unsafe & Casts', link: '/Ownership/Unsafe_and_Casts' },
          { text: 'Unsafe vs Unverified', link: '/Ownership/Unsafe_vs_Unverified' },
          { text: 'Null & Error Handling', link: '/Ownership/Null_and_Error_Handling' }
        ]
      },
      {
        text: 'Generic Programming',
        items: [
          { text: 'Compile Time', link: '/Generic_Programming/Compile_Time' },
          { text: 'Macros', link: '/Generic_Programming/Macros' },
          { text: 'Operator Overloading', link: '/Generic_Programming/Operator_Overloading' },
          { text: 'Templates & Concepts', link: '/Generic_Programming/Templates_and_Concepts' }
        ]
      },
      {
        text: 'Standard Modules',
        items: [
          { text: 'Alloc', link: '/Standard_Modules/Alloc' },
          { text: 'Arena', link: '/Standard_Modules/Arena' },
          { text: 'Expected', link: '/Standard_Modules/Expected' },
          { text: 'HashMap & HashSet', link: '/Standard_Modules/HashMap_HashSet' },
          { text: 'IO', link: '/Standard_Modules/IO' },
          { text: 'Math', link: '/Standard_Modules/Math' },
          { text: 'Optional', link: '/Standard_Modules/Optional' },
          { text: 'Span', link: '/Standard_Modules/Span' },
          { text: 'String', link: '/Standard_Modules/String' },
          { text: 'UniquePtr', link: '/Standard_Modules/UniquePtr' },
          { text: 'Vector', link: '/Standard_Modules/Vector' }
        ]
      },
      {
        text: 'Interoperability',
        items: [
          { text: 'C Interoperability', link: '/Interoperability/C_Interoperability' },
          { text: 'C++ Interoperability', link: '/Interoperability/Cpp_Interoperability' }
        ]
      },
      {
        text: 'Reference',
        items: [
          { text: 'Benchmarks', link: '/BENCHMARKS' }
        ]
      }
    ],
    search: {
      provider: 'local'
    },
    socialLinks: [
      { icon: 'github', link: 'https://github.com/vynlang/vyn' }
    ],
    footer: {
      message: 'Documentation for Vyn',
      copyright: 'Vyn language project'
    }
  }
})
