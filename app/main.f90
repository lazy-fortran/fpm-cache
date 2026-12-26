program fpm_cache
    !! fpm plugin: `fpm cache <command> ...` runs `fpm <command> ...` with the
    !! Fortran compiler replaced by a fortcache link of the same name.
    use, intrinsic :: iso_fortran_env, only: error_unit
    use fortcache_os, only: PATH_LEN, os_exec, os_mkdir_p, os_symlink, os_executable
    use fortcache_core, only: cache_dir, find_compiler
    use fortstd_status, only: status_t
    use fortstd_system, only: system_set_variable
    implicit none
    character(len=PATH_LEN), allocatable :: args(:), argv(:)
    character(len=PATH_LEN) :: fortcache, compiler, real_compiler, link_dir, link, fpm
    type(status_t) :: status
    integer :: i, n
    logical :: ok

    n = command_argument_count()
    allocate (args(n))
    do i = 1, n
        call get_command_argument(i, args(i))
    end do
    if (n == 0) call usage(2)
    if (trim(args(1)) == '--help' .or. trim(args(1)) == '-h') call usage(0)

    call which('fortcache', fortcache)
    if (len_trim(fortcache) == 0) then
        write (error_unit, '(a)') 'fpm-cache: fortcache is not on PATH; install '// &
            'https://github.com/lazy-fortran/fortcache'
        call exit(127)
    end if
    select case (trim(args(1)))
    case ('stats')
        call os_exec([character(len=PATH_LEN) :: fortcache, '--stats'])
        call exit(127)
    case ('clear')
        call os_exec([character(len=PATH_LEN) :: fortcache, '--clear'])
        call exit(127)
    end select

    ! The compiler fpm would use: --compiler, then FPM_FC, then gfortran.
    compiler = ''
    allocate (argv(0))
    i = 1
    do while (i < n)
        i = i + 1
        if (trim(args(i)) == '--compiler' .and. i < n) then
            compiler = args(i + 1)
            i = i + 1
        else if (args(i)(1:11) == '--compiler=') then
            compiler = args(i)(12:)
        else
            argv = [argv, args(i)]
        end if
    end do
    if (len_trim(compiler) == 0) call get_environment_variable('FPM_FC', compiler)
    if (len_trim(compiler) == 0) compiler = 'gfortran'
    call find_compiler(compiler, real_compiler)
    if (len_trim(real_compiler) == 0) then
        write (error_unit, '(a)') 'fpm-cache: compiler not found: '//trim(compiler)
        call exit(127)
    end if

    ! The link keeps the compiler's name, so fpm picks the same flags.
    link_dir = trim(cache_dir())//'/bin'
    link = trim(link_dir)//'/'//base(compiler)
    ok = os_mkdir_p(trim(link_dir))
    if (ok) ok = os_symlink(trim(fortcache), trim(link))
    if (.not. ok) then
        write (error_unit, '(a)') 'fpm-cache: cannot create '//trim(link)
        call exit(1)
    end if
    call system_set_variable('FORTCACHE_COMPILER', trim(real_compiler), status)

    call which('fpm', fpm)
    if (len_trim(fpm) == 0) then
        write (error_unit, '(a)') 'fpm-cache: fpm is not on PATH'
        call exit(127)
    end if
    argv = [character(len=PATH_LEN) :: fpm, args(1), argv, '--compiler', link]
    call os_exec(argv)
    write (error_unit, '(a)') 'fpm-cache: cannot run '//trim(fpm)
    call exit(127)

contains

    subroutine usage(code)
        integer, intent(in) :: code

        write (error_unit, '(a)') &
            'usage: fpm cache build|test|run|install [fpm options]', &
            '       fpm cache stats|clear'
        call exit(code)
    end subroutine usage

    subroutine which(name, path)
        character(len=*), intent(in) :: name
        character(len=PATH_LEN), intent(out) :: path
        character(len=32768) :: path_var
        integer :: start, colon, stop

        path = ''
        call get_environment_variable('PATH', path_var)
        start = 1
        do while (start <= len_trim(path_var))
            colon = index(path_var(start:), ':')
            stop = len_trim(path_var)
            if (colon > 0) stop = start + colon - 2
            path = path_var(start:stop)//'/'//name
            start = stop + 2
            if (os_executable(path)) return
        end do
        path = ''
    end subroutine which

    function base(path) result(name)
        character(len=*), intent(in) :: path
        character(len=PATH_LEN) :: name

        name = path(index(path, '/', back=.true.) + 1:)
    end function base

end program fpm_cache
